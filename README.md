# DevOps O&Si Challenge — Dockerized Web Server with CI/CD

A minimal nginx-based web server, containerized with Docker, built and
published automatically via GitHub Actions, and deployable to OpenShift
(or any local Docker host).

The page displays: **"Hello DevOps O&Si `<Name>` + the date/time the
container started"** — so every fresh build/deploy visibly proves the
pipeline ran.

---

## 1. Project Structure

```
devops-cicd-challenge/
├── app/
│   ├── index.html.template   # webpage with __NAME__ / __DATE__ placeholders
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

**Before building:** open `Dockerfile` and `openshift/deployment.yaml`
and replace `YourName` / `YOUR_DOCKERHUB_USERNAME` with your own values.

---

## 3. Docker Containerization

Build the image locally:

```bash
docker build -t devops-cicd-challenge:local .
```

Design choices for an efficient, best-practice image:
- Small Alpine-based base image.
- Only two files copied in (`COPY` layers kept minimal for build cache).
- Runs as a non-root user (OpenShift/Kubernetes best practice).
- Single responsibility entrypoint script, no unnecessary packages installed.

---

## 4. Container Registry

Image is published to **Docker Hub**: `YOUR_DOCKERHUB_USERNAME/devops-cicd-challenge`

Manual push (for local testing, before wiring up CI/CD):

```bash
docker login
docker tag devops-cicd-challenge:local YOUR_DOCKERHUB_USERNAME/devops-cicd-challenge:latest
docker push YOUR_DOCKERHUB_USERNAME/devops-cicd-challenge:latest
```

Once published, anyone can pull it directly:

```bash
docker pull YOUR_DOCKERHUB_USERNAME/devops-cicd-challenge:latest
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

### One-time setup

1. Push this project to a GitHub repository.
2. In Docker Hub, create an **Access Token** (Account Settings → Security).
3. In the GitHub repo, go to **Settings → Secrets and variables → Actions**
   and add:
   - `DOCKERHUB_USERNAME` — your Docker Hub username
   - `DOCKERHUB_TOKEN` — the access token from step 2
4. Edit `IMAGE_NAME` in the workflow file to match your Docker Hub username.
5. Commit and push to `main` — the Actions tab will show the pipeline run.

---

## 6. Deployment — OpenShift (trial cluster)

1. Sign up for a free [Red Hat OpenShift trial](https://www.redhat.com/en/technologies/cloud-computing/openshift/try-it) (60 days).
2. Install the `oc` CLI and log in:
   ```bash
   oc login --token=<your-token> --server=<your-cluster-api-url>
   ```
3. Create (or select) a project:
   ```bash
   oc new-project devops-challenge
   ```
4. Apply the manifests:
   ```bash
   oc apply -f openshift/deployment.yaml
   oc apply -f openshift/service.yaml
   oc apply -f openshift/route.yaml
   ```
5. Get the public URL:
   ```bash
   oc get route devops-cicd-challenge -o jsonpath='{.spec.host}'
   ```
6. Open `https://<that-host>` in a browser — you should see the
   "Hello DevOps O&Si" page with the current date.

**Environment variables:** `CANDIDATE_NAME` is set in
`openshift/deployment.yaml` under `env:`. Edit it there to display your
own name.

---

## 7. Deployment — Local Docker (alternative)

If you don't want to wait on a cluster, this is fully equivalent locally:

```bash
docker run -d \
  --name devops-cicd-challenge \
  -p 8080:8080 \
  -e CANDIDATE_NAME="Your Name" \
  YOUR_DOCKERHUB_USERNAME/devops-cicd-challenge:latest
```

---

## 8. Run and Verify

- **OpenShift:** visit the Route URL printed in step 6 above.
- **Local Docker:** visit `http://localhost:8080`.
- You should see:
  > Hello DevOps O&Si `<Your Name>`
  > `<current date and time>`

To confirm the pipeline is actually driving deployments (not just a
static page), redeploy and check that the timestamp updates:

```bash
# OpenShift
oc rollout restart deployment/devops-cicd-challenge

# Local Docker
docker restart devops-cicd-challenge
```

---

## 9. Additional Considerations

- **Why nginx-unprivileged + port 8080:** OpenShift's default Security
  Context Constraints (SCC) forbid containers from running as root or
  binding to ports below 1024. Using an image built for this avoids
  needing custom SCCs.
- **Image tagging strategy:** every build is tagged with both `latest`
  and the Git commit SHA, so any previous build can be redeployed
  precisely if needed.
- **Secrets:** Docker Hub credentials are stored as encrypted GitHub
  Actions secrets, never committed to the repo.
- **Possible extensions:** add a `test` stage to the pipeline (e.g.
  `curl` the running container and check for HTTP 200 before
  considering the build successful), or trigger an OpenShift rollout
  automatically from the pipeline via `oc` CLI / webhook once deployed.
