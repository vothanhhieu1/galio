---
title: CI/CD Integration
description: Two GitHub Actions pipelines (Kubernetes and Docker) implementing SLSA L2, Sigstore signing, SPDX SBOM, Trivy scanning, and least-privilege permissions.
---

# CI/CD Integration

Two workflow templates are provided — one per **deployment strategy**. Each covers all three environments (dev → UAT → production). Choose one and delete the other.

```
.github/workflows/
  ci-cd-k8s.yml       ← deploy via kubectl
  ci-cd-docker.yml    ← deploy via SSH + docker run
```

::: warning Keep only one active
Both files listen to the same triggers. Delete the one you don't use.
:::

---

## Standards implemented

| Standard | What it provides | Reference |
|----------|-----------------|-----------|
| **SLSA L2** | Build provenance attestation — links image digest to source commit and workflow run | [slsa.dev](https://slsa.dev) |
| **Sigstore / cosign** | Keyless image signing via GitHub OIDC — no long-lived signing key | [sigstore.dev](https://sigstore.dev) |
| **SPDX** | Software Bill of Materials (SBOM) listing every dependency in the image | [spdx.dev](https://spdx.dev) |
| **NIST SP 800-190** | Container vulnerability scanning with Trivy gates every deploy | [nvlpubs.nist.gov](https://nvlpubs.nist.gov/nistpubs/SpecialPublications/NIST.SP.800-190.pdf) |
| **CIS Docker Benchmark** | Trivy checks for known CVEs against CIS controls | [cisecurity.org](https://www.cisecurity.org/benchmark/docker) |
| **OpenSSF** | Least-privilege `permissions: {}` at workflow level; per-job grants only | [openssf.org](https://openssf.org) |
| **OCI Image Spec** | Standard `org.opencontainers.image.*` labels on every image | [github.com/opencontainers](https://github.com/opencontainers/image-spec) |
| **SemVer** | Version naming: `v1.4.2-rc.1` → `v1.4.2` with no rebuild | [semver.org](https://semver.org) |

### Action pinning

::: tip Pin actions to commit SHA (recommended for production)
Using a tag like `actions/checkout@v4` means the tag could be moved to a different commit. Pin to the exact SHA instead:

```yaml
- uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af68  # v4.2.2
```

Use **Dependabot** or **Renovate** to keep pins up to date automatically.
:::

---

## Pipeline job graph

```
version
  │
  ├─ build (push + sign + SBOM + SLSA provenance)
  │     │
  │     └─ scan (Trivy → GitHub Security tab)
  │           │
  │    ┌──────┴──────┐
  │  deploy-dev   deploy-uat
  │
  └─ promote (retag RC + re-sign + re-attest)
        │
     deploy-prod (approval gate → rollout → auto-rollback)
```

**Scan gates deployment** — `deploy-dev` and `deploy-uat` depend on `scan`. A CRITICAL or HIGH CVE blocks the deploy until the image is fixed and rebuilt.

**Production skips rebuild** — when `v1.4.2` is tagged, the pipeline finds the RC image (`v1.4.2-rc.2`) that already passed scanning in UAT, retags it, re-signs it, and deploys. No new build, no new scan needed.

---

## Security: permissions model

```yaml
# Workflow level — deny everything
permissions: {}

# Per job — grant only what's needed
build:
  permissions:
    contents: read
    id-token: write      # OIDC for cosign + SLSA attestation
    attestations: write  # actions/attest-build-provenance

scan:
  permissions:
    contents: read
    security-events: write  # upload SARIF to GitHub Security tab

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
| Repository | `KUBECONFIG_DEV`, `KUBECONFIG_UAT` | All jobs |
| Repository | `DEPLOY_HOST_DEV`, `DEPLOY_HOST_UAT`, `DEPLOY_SSH_KEY` (dev/uat) | All jobs |
| **production environment** | `KUBECONFIG_PROD` | `deploy-prod` only, after approval |
| **production environment** | `DEPLOY_HOST_PROD`, `DEPLOY_SSH_KEY` (prod) | `deploy-prod` only, after approval |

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
git tag v1.4.2      && git push origin v1.4.2         # → retag → sign → prod (no rebuild)
```

---

## GitHub Environments

| Environment | Protection rules |
|-------------|-----------------|
| `development` | None — auto-deploys on every `develop` push |
| `uat` | Optional: 1 required reviewer (QA lead) |
| `production` | **Required:** 1–2 reviewers + 5–10 min wait timer |

---

## Option A — Kubernetes (`ci-cd-k8s.yml`)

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

# Least-privilege ServiceAccount (repeat for each namespace)
NAMESPACE=myapp-prod
kubectl create serviceaccount cicd-deployer -n $NAMESPACE
kubectl create role cicd-deployer \
  --verb=get,list,watch,update,patch \
  --resource=deployments,pods,replicasets \
  -n $NAMESPACE
kubectl create rolebinding cicd-deployer \
  --role=cicd-deployer \
  --serviceaccount=$NAMESPACE:cicd-deployer \
  -n $NAMESPACE

# Encode kubeconfig for the GitHub secret
kubectl create token cicd-deployer -n $NAMESPACE --duration=8760h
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
        - name: registry-credentials   # synced by pipeline on every deploy
      containers:
        - name: myapp
          image: registry.example.com/myapp:latest
          ports:
            - containerPort: 8080
          readinessProbe:
            httpGet:
              path: /health
              port: 8080
```

```bash
kubectl apply -f k8s/deployment.yaml -n myapp-dev
kubectl apply -f k8s/deployment.yaml -n myapp-uat
kubectl apply -f k8s/deployment.yaml -n myapp-prod
```

### Kustomize overlays

```
k8s/
  base/        deployment.yaml, kustomization.yaml
  overlays/
    dev/       1 replica
    uat/       2 replicas
    prod/      3 replicas + HPA + PodDisruptionBudget
```

Replace the `kubectl set image` step with:

```yaml
- name: Deploy
  run: |
    cd k8s/overlays/prod
    kustomize edit set image \
      registry.example.com/myapp="${{ env.IMAGE }}:${{ needs.version.outputs.tag }}"
    kubectl apply -k .
```

### Helm alternative

```yaml
- uses: azure/setup-helm@v4
- name: Deploy
  run: |
    helm upgrade myapp ./charts/myapp \
      --install --namespace myapp-prod \
      --set image.repository="${{ env.IMAGE }}" \
      --set image.tag="${{ needs.version.outputs.tag }}" \
      --set imagePullSecrets[0].name=registry-credentials \
      --atomic --timeout 10m
```

---

## Option B — Docker / SSH (`ci-cd-docker.yml`)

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

```bash
sudo usermod -aG docker $DEPLOY_USER
ssh-copy-id -i ~/.ssh/deploy_key.pub $DEPLOY_USER@host

sudo mkdir -p /etc/myapp
sudo tee /etc/myapp/prod.env > /dev/null <<'EOF'
DATABASE_URL=...
SECRET_KEY=...
EOF
sudo chmod 600 /etc/myapp/prod.env
```

### Production zero-downtime swap

```bash
# Start new container alongside running one
docker run -d --name myapp-prod-new --env-file /etc/myapp/prod.env "${IMAGE}:${TAG}"

# Health check — old container stays running if this fails
sleep 10
docker exec myapp-prod-new wget -q --spider http://localhost:8080/health || {
  docker rm -f myapp-prod-new; exit 1
}

# Swap
docker stop myapp-prod && docker rm myapp-prod
docker rename myapp-prod-new myapp-prod
```

---

## Supply chain verification

After any release, verify the image signature and provenance:

```bash
# Install cosign
brew install cosign   # or https://github.com/sigstore/cosign/releases

# Verify signature
cosign verify \
  --certificate-identity-regexp "https://github.com/<org>/<repo>/.github/workflows/" \
  --certificate-oidc-issuer "https://token.actions.githubusercontent.com" \
  registry.example.com/myapp:v1.4.2

# Verify SLSA provenance attestation
cosign verify-attestation \
  --type slsaprovenance \
  --certificate-identity-regexp "https://github.com/<org>/<repo>/.github/workflows/" \
  --certificate-oidc-issuer "https://token.actions.githubusercontent.com" \
  registry.example.com/myapp:v1.4.2

# Download SBOM
cosign download sbom registry.example.com/myapp:v1.4.2
```
