---
title: Claude Code Skills
description: Reusable Claude Code slash commands shipped with this repo — install once, use in any project.
---

# Claude Code Skills

This repo ships reusable Claude Code skills (slash commands). Install them once and use them in any project on your machine.

## Available skills

| Skill | Command | What it does |
|-------|---------|-------------|
| **setup-cicd** | `/setup-cicd` | Scaffold a complete GitHub Actions CI/CD pipeline (dev → UAT → production) for any project |

---

## Install

### One-liner (all skills)

```bash
git clone <repo-url> infra
cd infra
bash scripts/install-skills.sh
```

### From an existing clone

```bash
# Install all skills
bash scripts/install-skills.sh

# Install one skill only
bash scripts/install-skills.sh setup-cicd

# Overwrite if already installed
bash scripts/install-skills.sh --force
```

### Manual (copy a single skill)

```bash
mkdir -p ~/.claude/skills/setup-cicd
cp .claude/skills/setup-cicd/SKILL.md ~/.claude/skills/setup-cicd/SKILL.md
```

::: info Restart required
Restart Claude Code (or open a new session) after installing skills for them to appear in the `/` menu.
:::

---

## `/setup-cicd`

Scaffold a complete GitHub Actions CI/CD pipeline for **any project** — Kubernetes or Docker — in under a minute.

### What gets created

| File | Description |
|------|-------------|
| `.github/workflows/ci-cd.yml` | Full pipeline — develop → UAT → production |
| `k8s/deployment.yaml` | Kubernetes Deployment + Service manifest *(k8s only)* |

The pipeline includes:

| Standard | Implementation |
|----------|---------------|
| **SLSA L2** | `actions/attest-build-provenance` — links image digest to source commit |
| **Sigstore** | Keyless image signing via GitHub OIDC (cosign) |
| **SPDX SBOM** | `anchore/sbom-action` — full dependency list per build |
| **Trivy scan** | Gates every deploy — CRITICAL/HIGH CVEs block promotion |
| **OpenSSF** | `permissions: {}` workflow-wide; per-job least-privilege grants |
| **OCI labels** | `org.opencontainers.image.*` on every image |

### Usage

```
/setup-cicd [deploy-type] [app-name] [registry-domain] [port] [health-path]
```

| Argument | Values | Default |
|----------|--------|---------|
| `deploy-type` | `k8s` or `docker` | asks |
| `app-name` | image/container name | auto-detected from directory |
| `registry-domain` | e.g. `registry.example.com` | asks |
| `port` | container port | auto-detected or `8080` |
| `health-path` | health check endpoint | auto-detected or `/health` |

### Examples

```bash
# Interactive — Claude detects what it can, asks for the rest
/setup-cicd

# Specify deploy type only
/setup-cicd k8s
/setup-cicd docker

# Fully automated — no prompts
/setup-cicd k8s myapi registry.example.com 3000 /health
/setup-cicd docker frontend registry.example.com 80 /
/setup-cicd k8s worker registry.example.com 8080 /readyz
```

### What Claude detects automatically

Before asking you anything, the skill inspects the project:

- **app-name** — current directory name (lowercased)
- **port** — scans `Dockerfile` (`EXPOSE`), `package.json`, and main source files
- **health-path** — scans for `/health`, `/healthz`, `/ping`, `/status`, `/ready`, `/readyz`

It only asks for values it cannot detect.

### After running

The skill prints a checklist:

```
1. Create GitHub Environments (development / uat / production)
2. Add repository secrets  — REGISTRY_DOMAIN, REGISTRY_USERNAME, REGISTRY_PASSWORD
                             KUBECONFIG_DEV, KUBECONFIG_UAT         (k8s)
                             DEPLOY_USER, DEPLOY_SSH_KEY, hosts     (docker)
3. Add production environment secrets — KUBECONFIG_PROD or DEPLOY_HOST_PROD
4. Apply Kubernetes manifests          (k8s only)
5. Push to deploy
```

### Deploy workflow (after setup)

```bash
# Develop → auto-deploys to dev on every push
git push origin develop

# Cut an RC for UAT
git tag v1.0.0-rc.1 && git push origin v1.0.0-rc.1

# Re-test after fixes
git tag v1.0.0-rc.2 && git push origin v1.0.0-rc.2

# Promote to production (no rebuild — same image bytes as UAT)
git tag v1.0.0 && git push origin v1.0.0
```

---

## Skill file structure

Skills are stored under `.claude/skills/` in this repo and `~/.claude/skills/` on your machine:

```
.claude/skills/
  setup-cicd/
    SKILL.md        ← skill definition (instructions + templates)
```

The install script copies `.claude/skills/*/` to `~/.claude/skills/*/`, making skills available across all your projects.

---

## Contributing a new skill

1. Create `.claude/skills/<skill-name>/SKILL.md`
2. Add frontmatter: `name`, `description`, `argument-hint`, `allowed-tools`
3. Write clear instructions — include templates for any files Claude should generate
4. Test: `bash scripts/install-skills.sh --force && /skill-name`
5. Document it in this page
