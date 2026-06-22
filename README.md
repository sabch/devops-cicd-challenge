# DevOps O&Si Challenge — Dockerized Web Server with CI/CD

A minimal nginx-based web server, containerized with Docker, built and
published automatically via GitHub Actions, and deployed to OpenShift.

**Live deployment:**
https://devops-cicd-challenge-artur-sahurov-dev.apps.rm1.0a51.p1.openshiftapps.com

**Source repo:** https://github.com/sabch/devops-cicd-challenge
**Image:** https://hub.docker.com/r/sabchy/devops-cicd-challenge

> Note: this runs on the free OpenShift Developer Sandbox, which
> auto-idles workloads after extended inactivity. If the link above isn't
> loading, it just needs a quick restart — see [section 9](#9-openshift-developer-sandbox-auto-idle).

The page displays **"Hello DevOps O&Si Arturs"**, the current date/time
the container started, and the VodafoneZiggo logo.

---

## 1. Project Structure

```
devops-cicd-challenge/
├── app/
│   ├── index.html.template   # webpage with __NAME__ / __DATE__ placeholders
│   ├── entrypoint.sh          # fills placeholders at container startup
│   └── ziggo.png              # company logo shown on the page
├── Dockerfile
├── .github/workflows/
│   └── docker-build-push.yml  # CI/CD pipeline
├── openshift/
│   ├── deployment.yaml
│   ├── service.yaml
│   └── route.yaml
└── README.md
```

---

## 2. Web Server and Webpage

- Base web server: **nginx**, via `nginxinc/nginx-unprivileged` — an
  official image pre-configured to run as a non-root user and listen on
  port `8080`, since OpenShift assigns containers a random non-root UID
  by default and blocks privileged port 80.
- `entrypoint.sh` substitutes `__NAME__` and `__DATE__` in the HTML
  template with the `CANDIDATE_NAME` environment variable and the
  current local timestamp, then starts nginx in the foreground.
- The VodafoneZiggo logo (`ziggo.png`) is copied into the image alongside
  the page and displayed above the heading.

---

## 3. Docker Containerization

Build the image locally:

```bash
docker build -t devops-cicd-challenge:local .
```

Run it:

```bash
docker run -d --name devops-cicd-challenge -p 8080:8080 \
  -e CANDIDATE_NAME="Arturs" devops-cicd-challenge:local
```

Visit `http://localhost:8080`.

Design choices for an efficient, best-practice image:
- Small Alpine-based base image.
- Minimal `COPY` layers, kept separate for effective build caching.
- Runs as a non-root user (OpenShift/Kubernetes best practice).
- `tzdata` installed and `TZ` set so timestamps reflect local time
  (Europe/Amsterdam) instead of UTC.
- Single-responsibility entrypoint script, no unnecessary packages.

---

## 4. Container Registry

Image is published to **Docker Hub**: `sabchy/devops-cicd-challenge`

```bash
docker login
docker tag devops-cicd-challenge:local sabchy/devops-cicd-challenge:latest
docker push sabchy/devops-cicd-challenge:latest
```

Anyone can pull it directly:

```bash
docker pull sabchy/devops-cicd-challenge:latest
```

---

## 5. CI/CD Pipeline (GitHub Actions)

Defined in `.github/workflows/docker-build-push.yml`.

**Trigger:** every push to the `main` branch.

**Stages:**
1. Checkout source code
2. Set up Docker Buildx
3. Log in to Docker Hub
4. Build the image and push it tagged both `:latest` and `:<commit-sha>`

### One-time setup performed

1. Created a Docker Hub Access Token (Account Settings → Security).
2. Added two GitHub repo secrets (Settings → Secrets and variables → Actions):
   - `DOCKERHUB_USERNAME`
   - `DOCKERHUB_TOKEN`
3. Pushed to `main` — the pipeline runs automatically on every push,
   visible under the repo's **Actions** tab.

---

## 6. Deployment — OpenShift (Developer Sandbox)

1. Used the free **OpenShift Developer Sandbox**
   (https://developers.redhat.com/developer-sandbox) — an instant,
   hosted cluster with no installation required. (Note: the "Red Hat
   OpenShift Container Platform" self-managed trial is a *different*
   product that requires installing OpenShift on your own
   infrastructure — not needed for this challenge.)
2. Installed the `oc` CLI and logged in:
   ```bash
   oc login --token=<your-token> --server=<your-cluster-api-url>
   ```
3. Applied the manifests:
   ```bash
   oc apply -f openshift/deployment.yaml
   oc apply -f openshift/service.yaml
   oc apply -f openshift/route.yaml
   ```
4. Got the public URL:
   ```bash
   oc get route devops-cicd-challenge -o jsonpath='{.spec.host}'
   ```

`openshift/deployment.yaml` pins the image to an exact commit-SHA tag
(rather than `:latest`) — see the troubleshooting notes below for why.

---

## 7. Updating the Deployment

The full loop used any time the app changes:

1. Edit code (e.g. `app/index.html.template`, `Dockerfile`).
2. `docker build` + `docker run` locally to sanity-check.
3. `git add . && git commit -m "..." && git push` — triggers the pipeline.
4. Wait for the GitHub Actions run to go green.
5. `git log -1 --format=%H` to get the new commit SHA.
6. Update the `image:` tag in `openshift/deployment.yaml` to that SHA.
7. `oc apply -f openshift/deployment.yaml`
8. `oc get pods` until `Running` / `1/1`, then verify the live URL.

---

## 8. Run and Verify

Visit the Route URL above. You should see the logo, the greeting, and
the current local date/time.

To prove the pipeline is actually driving deployments (not a static
page), redeploy and confirm the timestamp updates:

```bash
oc rollout restart deployment/devops-cicd-challenge
```

---

## 9. OpenShift Developer Sandbox auto-idle

The free sandbox automatically scales workloads to 0 replicas after
extended inactivity (or if a deployment ever enters a crash loop). This
is expected platform behavior, not an application bug. If the live URL
isn't responding, bring it back in seconds:

```bash
oc scale deployment/devops-cicd-challenge --replicas=1
oc get pods
```

---

## 10. Troubleshooting Notes (real issues hit during this build)

**1. `chmod: Operation not permitted` during `docker build`**
The base image already runs as a non-root user by default, so a plain
`RUN chmod +x` on a root-owned copied file fails. Fixed by setting the
permission directly during copy instead: `COPY --chmod=755 ...`.

**2. `Permission denied` writing `index.html` at container startup —
worked fine locally, failed only on OpenShift**
OpenShift assigns each pod a random, non-deterministic UID at runtime,
but always sets the container's **primary group to `0` (root)**.
Granting group-write access in the image (`chown nginx:0` + `chmod 770`
on the target directory) makes the directory writable in both contexts:
locally via the owning user, and on OpenShift via the shared root group.
Diagnosed using `oc debug deployment/...` to get an interactive shell
with the exact runtime UID/GID OpenShift assigns.

**3. Pod kept running an old, broken image even after
`oc rollout restart`**
Docker Hub's registry/CDN briefly served a stale manifest for the
mutable `:latest` tag right after a push, so OpenShift kept re-pulling
the same old layer. Deploying against the exact commit-SHA tag (also
pushed by the pipeline alongside `:latest`) bypassed this, since that
tag is immutable and uniquely identifies the build.

**4. Page showed a time 2 hours behind local time**
Containers default to UTC. Fixed by installing `tzdata` in the image
and setting `ENV TZ=Europe/Amsterdam`.

**5. `git push` rejected — file exceeds GitHub's 100 MB limit**
The `oc.exe` CLI binary was accidentally staged alongside the project
files. Removed it from tracking and added it to `.gitignore`:
```bash
git rm --cached oc.exe
echo oc.exe >> .gitignore
```

---

## 11. Additional Considerations

- **Why nginx-unprivileged + port 8080:** OpenShift's default Security
  Context Constraints (SCC) forbid containers from running as root or
  binding to ports below 1024.
- **Image tagging strategy:** every build is tagged with both `latest`
  and the Git commit SHA, so any previous build can be redeployed
  precisely, and the SHA tag sidesteps registry caching issues tied to
  mutable tags.
- **Secrets:** Docker Hub credentials are stored as encrypted GitHub
  Actions secrets, never committed to the repo.
- **Possible extensions:** add a `test` stage to the pipeline (e.g.
  `curl` the running container and check for HTTP 200 before
  considering the build successful), or trigger an OpenShift rollout
  automatically from the pipeline via the `oc` CLI.
