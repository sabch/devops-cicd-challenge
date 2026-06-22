# DevOps O&Si Challenge — Dockerized Web Server with CI/CD

A minimal nginx-based web server, containerized with Docker, built and
published automatically via GitHub Actions, and deployed to OpenShift.

**Live deployment:**
https://devops-cicd-challenge-artur-sahurov-dev.apps.rm1.0a51.p1.openshiftapps.com

**Source repo:** https://github.com/sabch/devops-cicd-challenge
**Image:** https://hub.docker.com/r/sabchy/devops-cicd-challenge

The page displays: **"Hello DevOps O&Si Arturs" + the date/time the
container started** — so every fresh build/deploy visibly proves the
pipeline ran.

---

## 1. Project Structure

```
devops-cicd-challenge/
├── app/
│   ├── index.html.template   # webpage with __NAME__ / __DATE__ placeholders
│   ├── ziggo.png             #image
│   └── entrypoint.sh         # fills placeholders at container startup
├── Dockerfile
├── .github/workflows/
│   └── docker-build-push.yml # CI/CD pipeline
├── openshift/
│   ├── deployment.yaml
│   ├── service.yaml
│   └── route.yaml
└── README.md
```

---

## 2. Web Server and Webpage

- Base web server: **nginx** (via `nginxinc/nginx-unprivileged`, an
  official image pre-configured to run as a non-root user and listen on
  port `8080` — required because OpenShift assigns containers a random
  non-root UID by default and blocks privileged port 80).
- `entrypoint.sh` substitutes `__NAME__` and `__DATE__` in the HTML
  template with the `CANDIDATE_NAME` environment variable and the
  current timestamp, then starts nginx in the foreground.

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
- Only two files copied in (`COPY` layers kept minimal for build cache).
- Runs as a non-root user (OpenShift/Kubernetes best practice).
- Single responsibility entrypoint script, no unnecessary packages installed.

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
3. Pushed to `main` — pipeline runs automatically on every push, visible
   under the repo's **Actions** tab.

---

## 6. Deployment — OpenShift (Developer Sandbox)

1. Used the free **OpenShift Developer Sandbox**
   (https://developers.redhat.com/developer-sandbox) — an instant, hosted
   cluster with no installation required (the "Red Hat OpenShift Container
   Platform" self-managed trial is a different product that requires
   installing OpenShift on your own infrastructure — not needed here).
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

---

## 7. Run and Verify

Visit the Route URL above. You should see:
> Hello DevOps O&Si Arturs
> `<current date and time>`

To prove the pipeline is actually driving deployments (not a static page),
redeploy and confirm the timestamp updates:

```bash
oc rollout restart deployment/devops-cicd-challenge
```

---

## 8. Troubleshooting Notes (real issues hit during this build)

**1. `chmod: Operation not permitted` during `docker build`**
The base image already runs as a non-root user by default, so a plain
`RUN chmod +x` on a root-owned copied file fails. Fixed by setting the
permission directly during copy instead: `COPY --chmod=755 ...`.

**2. `Permission denied` writing `index.html` at container startup, only
on OpenShift (worked fine locally)**
OpenShift assigns each pod a random, non-deterministic UID at runtime —
but always sets the container's **primary group to `0` (root)**. Granting
group-write access in the image (`chown nginx:0` + `chmod 770` on the
target directory) makes the directory writable under both contexts:
locally via the owning user, and on OpenShift via the shared root group.

**3. Pod kept running an old, broken image even after `oc rollout restart`**
Docker Hub's registry/CDN briefly served a stale manifest for the mutable
`:latest` tag right after a push, so OpenShift kept re-pulling the same
old (broken) layer despite `imagePullPolicy: Always`. Deploying against
the exact commit-SHA tag (also pushed by the pipeline alongside `:latest`)
bypassed this, since that tag is immutable and uniquely identifies the
build. Diagnosed by comparing `docker pull` + `id`/`ls -la` output locally
against what `oc debug deployment/...` showed running in the cluster.

---

## 9. Additional Considerations

- **Why nginx-unprivileged + port 8080:** OpenShift's default Security
  Context Constraints (SCC) forbid containers from running as root or
  binding to ports below 1024.
- **Image tagging strategy:** every build is tagged with both `latest`
  and the Git commit SHA, so any previous build can be redeployed
  precisely, and the SHA tag sidesteps registry caching issues with
  mutable tags.
- **Secrets:** Docker Hub credentials are stored as encrypted GitHub
  Actions secrets, never committed to the repo.
- **Possible extensions:** add a `test` stage to the pipeline (e.g.
  `curl` the running container and check for HTTP 200 before
  considering the build successful), or trigger an OpenShift rollout
  automatically from the pipeline via the `oc` CLI.
