---
title: CI/CD Integration
description: GitHub Actions pipeline (Kubernetes and Docker/SSH) with Trivy scanning and least-privilege permissions.
---

# CI/CD Integration

Two workflow templates are provided — one per **deployment strategy**. Each covers all three environments (dev → UAT → production). Choose one and delete the other.

```
.github/workflows/
  ci-cd.yml       ← deploy via SSH + docker compose
```

---

## Pipeline job graph

```
version
  │
  ├─ build (docker build + push)
  │     │
  │     └─ scan (Trivy → markdown report artifact)
  │           │
  │    ┌──────┴──────┐
  │  deploy-dev   deploy-uat
  │
  └─ promote (retag RC → latest)
        │
     deploy-prod
```

**Scan does not block deployment** — report is uploaded as a markdown artifact for developers to review and fix.

**Production skips rebuild** — when `v1.4.2` is tagged, the pipeline finds the RC image (`v1.4.2-rc.1`) already deployed to UAT, retags it, and deploys. No new build.

---

## Security: permissions model

```yaml
# Workflow level — deny everything
permissions: {}

# Per job — grant only what's needed
build:
  permissions:
    contents: read

scan:
  permissions:
    contents: read

deploy-*:
  permissions:
    contents: read
```

Even if a runner is compromised, it cannot write to the repository, push packages, or access other secrets beyond what the job explicitly needs.

---

## Security: secret isolation

Production secrets live in the `production` **environment**, not at repository level. They are never injected into dev or UAT jobs.

| Where to store | Secret | Accessible in |
|---|---|---|
| Repository | `REGISTRY_DOMAIN`, `REGISTRY_USERNAME`, `REGISTRY_PASSWORD` | All jobs |
| Repository | `DEPLOY_HOST_DEV`, `DEPLOY_HOST_UAT`, `DEPLOY_USER`, `DEPLOY_SSH_KEY` | All jobs |
| **production environment** | `DEPLOY_HOST_PROD`, `DEPLOY_SSH_KEY` | `deploy-prod` only, after approval |

Add environment secrets at **Settings → Environments → production → Environment secrets**.

---

## Version naming

| Stage | Git action | Image tag |
|-------|-----------|-----------|
| Development | Push to `develop` | `myapp:dev-a1b2c3d` |
| UAT | `git tag v1.4.2-rc.1` | `myapp:v1.4.2-rc.1` |
| UAT re-test | `git tag v1.4.2-rc.2` | `myapp:v1.4.2-rc.2` |
| Production | `git tag v1.4.2` | `myapp:v1.4.2` + `latest` |

```bash
git tag v1.4.2-rc.1 && git push origin v1.4.2-rc.1   # → build → scan → UAT
git tag v1.4.2-rc.2 && git push origin v1.4.2-rc.2   # → build → scan → UAT re-test
git tag v1.4.2      && git push origin v1.4.2         # → retag → prod (no rebuild)
```

---

## GitHub Environments

| Environment | Protection rules |
|-------------|-----------------|
| `development` | None — auto-deploys on every `develop` push |
| `uat` | Optional: 1 required reviewer (QA lead) |
| `production` | **Required:** 1–2 reviewers + wait timer |

---

## Vulnerability Scanning

Trivy scans every image for CRITICAL and HIGH CVEs after each build.

The report is:
- Rendered in the **job summary** (shareable URL in GitHub Actions)
- Uploaded as a **markdown artifact** (`trivy-report-<tag>.md`) retained for 30 days

Scanning does **not** block deployment. Download the report, fix issues, then redeploy.

---

## Option A — Kubernetes (`ci-cd.yml` with k8s deploy)

### Required secrets

| Where | Secret |
|-------|--------|
| Repository | `REGISTRY_DOMAIN`, `REGISTRY_USERNAME`, `REGISTRY_PASSWORD` |
| Repository | `KUBECONFIG_DEV`, `KUBECONFIG_UAT` |
| production environment | `KUBECONFIG_PROD` |

### One-time cluster setup

```bash
# Namespaces
kubectl create namespace myapp-dev
kubectl create namespace myapp-uat
kubectl create namespace myapp-prod

# Encode kubeconfig for the GitHub secret
kubectl config view --minify --flatten | base64
```

### Base Deployment manifest

```yaml
# k8s/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
spec:
  replicas: 2
  selector:
    matchLabels:
      app: myapp
  template:
    metadata:
      labels:
        app: myapp
    spec:
      imagePullSecrets:
        - name: registry-credentials
      containers:
        - name: myapp
          image: registry.example.com/myapp:latest
          ports:
            - containerPort: 8080
```

```bash
kubectl apply -f k8s/deployment.yaml -n myapp-dev
kubectl apply -f k8s/deployment.yaml -n myapp-uat
kubectl apply -f k8s/deployment.yaml -n myapp-prod
```

---

## Option B — Docker / SSH + Compose (`ci-cd.yml` with docker deploy)

### Required secrets

| Where | Secret |
|-------|--------|
| Repository | `REGISTRY_DOMAIN`, `REGISTRY_USERNAME`, `REGISTRY_PASSWORD` |
| Repository | `DEPLOY_USER`, `DEPLOY_SSH_KEY` (dev/uat key), `DEPLOY_HOST_DEV`, `DEPLOY_HOST_UAT` |
| production environment | `DEPLOY_HOST_PROD`, `DEPLOY_SSH_KEY` (separate prod key) |

::: tip Use separate SSH keys per environment
A separate SSH key for production means a compromised dev/UAT key cannot reach the production host.
:::

### One-time host setup

Each server requires a compose directory containing `docker-compose.yml` and `.env`:

```bash
mkdir -p /opt/myapp
```

**`/opt/myapp/docker-compose.yml`**

```yaml
services:
  web:
    image: registry.example.com/myapp:${IMAGE_TAG}
    restart: unless-stopped
    env_file: .env
```

**`/opt/myapp/.env`**

```env
IMAGE_TAG=          # written automatically by CI on each deploy — do not set manually
HOST=0.0.0.0
PORT=80
NODE_ENV=production
# add other app vars below
```

> `IMAGE_TAG` is updated by `sed` in the deploy script on every run. All other vars are managed manually.

### Deploy flow (per environment)

```bash
cd /opt/myapp
sed -i "s/^IMAGE_TAG=.*/IMAGE_TAG=${TAG}/" .env || echo "IMAGE_TAG=${TAG}" >> .env
docker compose pull
docker compose up -d --remove-orphans
```

### SSH key setup

```bash
# Generate a dedicated keypair (never reuse personal keys)
ssh-keygen -t ed25519 -C "github-actions-deploy" -f ~/.ssh/github_actions_deploy -N ""

# Add public key to server
echo "<contents of github_actions_deploy.pub>" >> ~/.ssh/authorized_keys

# Add private key as GitHub secret: DEPLOY_SSH_KEY
```

Use a **separate keypair** for the production server.

---

## Registry: MinIO storage redirect

The registry (`registry.venizia.ai`) uses MinIO as its storage backend. By default the registry redirects Docker clients directly to MinIO's internal hostname (`minio:9000`), which GitHub Actions runners cannot resolve.

The registry is configured with:

```yaml
REGISTRY_STORAGE_REDIRECT_DISABLE: "true"
```

This makes the registry proxy all blob transfers itself — clients only ever talk to `registry.venizia.ai`.

See `infra/registry/docker-compose.yml` for the full configuration.
