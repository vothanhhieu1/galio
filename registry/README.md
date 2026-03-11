# Docker Registry (Phase 3)

Private Docker image registry with **HTTPS (Let's Encrypt)**, **basic auth**, **web UI**, optional **S3 storage**, and **CI/CD** integration. Caddy reverse proxy in front. Uses **Registry v3** (distribution/distribution v3.0.0) and **MinIO** for storage.

## Prerequisites

- Docker and Docker Compose
- **Domain name** with DNS pointing to your registry host
- Ports **80** and **443** open and reachable (Let's Encrypt needs port 80 for ACME challenge)
- `htpasswd` (from `apache2-utils` on Ubuntu) or Docker (for auth generation)
- Bash (use WSL or Git Bash on Windows for the setup scripts)

## Setup (First Time)

### 1. Configure your domain

```bash
cd registry
cp .env.example .env
# Edit .env and set your domain, e.g.:
# REGISTRY_DOMAIN=registry.example.com
```

Ensure DNS for your domain points to the host running the registry.

### 2. Generate auth credentials

```bash
chmod +x scripts/*.sh
./scripts/generate-auth.sh
# Enter username and password when prompted
# Use -f to overwrite: ./scripts/generate-auth.sh -f
```

### 3. Start the registry

```bash
docker compose up -d
```

Caddy will automatically obtain a Let's Encrypt certificate on the first request. Certificates are stored in the `caddy_data` volume and renewed automatically.

### 4. Access the Web UI

Open `https://registry.example.com` in your browser. Use the same credentials as `docker login`. The UI lets you browse images, view tags, and delete images.

## Configure Docker Client

Let's Encrypt certificates are trusted by default. **No** `insecure-registries` configuration needed.

## Push Images

```bash
# Login (use credentials from generate-auth.sh)
docker login registry.example.com

# Tag and push
docker tag myapp:latest registry.example.com/myapp:latest
docker push registry.example.com/myapp:latest
```

## Pull Images

```bash
docker login registry.example.com
docker pull registry.example.com/myapp:latest
```

## Verify

```bash
curl -u USER:PASS https://registry.example.com/v2/_catalog
curl -u USER:PASS https://registry.example.com/v2/myapp/tags/list
```

## Stop

```bash
docker compose down
```

Data persists in MinIO (`minio_data` volume). Let's Encrypt certificates persist in `caddy_data`.

## MinIO Storage

Registry uses **MinIO** (S3-compatible) for image storage by default.

- **MinIO ports**: Not exposed (internal only – accessible by registry and minio-init)
- Set `MINIO_ROOT_USER` and `MINIO_ROOT_PASSWORD` in `.env` for production

## Garbage Collection & Retention

- **GC**: `./scripts/garbage-collect.sh` (use `--dry-run` to preview)
- **Retention**: `./scripts/retention-policy.sh <repo> <keep_count> [exclude_tags]`
- [Garbage Collection](../docs/registry/garbage-collection.md) – GC details
- [Retention Rules](../docs/registry/retention-rules.md) – retention rules reference

## Production

See [Production Checklist](../docs/registry/production.md) for security, backups, monitoring, and HA checklist.

## CI/CD Integration

See [CI/CD Integration](../docs/registry/ci-cd.md) for examples with GitHub Actions, GitLab CI, and Jenkins.

## Registry UI Options

Choose a UI by using the appropriate compose file:

| UI | Command | Description |
|----|---------|-------------|
| **Joxit** (default) | `docker compose up -d` | Full-featured: browse, delete, search, tag history |
| **None** | `docker compose -f docker-compose.yml -f docker-compose.ui.none.yml up -d` | No UI, Caddy proxies directly to the registry |

**Building your own UI?** See [Custom UI](../docs/registry/custom-ui.md) for the Registry API reference, then mount your own `docker-compose.override.yml` with a custom `registry-ui` service.

## Operations

| Task | Command |
|------|---------|
| Start | `make up` |
| Stop | `make down` |
| Logs | `make logs` |
| Generate auth | `make auth` |
| Garbage collect | `make gc` / `make gc-dry` |
| Retention | `make retention REPO=myapp KEEP=10` |
| Backup volumes | `make backup` |
| Trust local CA | `make local-ca` |

## Overlays

| Overlay | Usage |
|---------|-------|
| No UI | `make no-ui` |
| Monitoring (Prometheus + Grafana) | `make monitoring-up` |
| Scheduled GC + backup (cron) | `make cron-up` |
| MinIO web console | `make minio-console-up` |
| Rate limiting (custom Caddy build) | `docker compose -f docker-compose.yml -f docker-compose.ratelimit.yml up -d --build` |

## Files

| Path | Purpose |
|------|---------|
| `docker-compose.yml` | Registry + MinIO + Joxit UI + Caddy |
| `docker-compose.ui.none.yml` | Override: no UI |
| `docker-compose.monitoring.yml` | Override: Prometheus + Grafana |
| `docker-compose.cron.yml` | Override: scheduled GC + backup |
| `docker-compose.minio-console.yml` | Override: MinIO web console |
| `docker-compose.ratelimit.yml` | Override: Caddy with rate limiting |
| `caddy/Caddyfile` | Caddy reverse proxy, Let's Encrypt, basic auth |
| `caddy/Dockerfile` | Custom Caddy build (rate limit plugin) |
| `config/crontab` | Cron schedule (edit before running cron overlay) |
| `config/prometheus.yml` | Prometheus scrape config |
| `scripts/generate-auth.sh` | Create Caddy basicauth config |
| `scripts/backup.sh` | Backup minio_data + caddy_data volumes |
| `scripts/setup-local-ca.sh` | Install Caddy internal CA for localhost dev |
| `config/auth/` | Caddy auth config (gitignored, created by script) |
| `../docs/registry/` | Full documentation (VitePress) |
| `.env` | Domain and credentials (copy from .env.example) |

## Registry v3 Notes

- **Released**: April 2025 (distribution/distribution v3.0.0)
- **API**: OCI Distribution Spec, `/v2` API unchanged – existing clients work
- **Config path**: `/etc/distribution/config.yml` (v2 used `/etc/docker/registry/config.yml`)
- **Removed**: OSS and Swift storage drivers
- **Joxit UI**: Supports both v2 and v3 registries

## Local Development (Without Domain)

For testing without a public domain, set `REGISTRY_DOMAIN=localhost` in `.env`. Caddy will use its internal CA. Add `localhost` to Docker's `insecure-registries` to push/pull.
