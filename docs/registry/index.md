---
title: Registry Overview
description: Private Docker image registry with HTTPS, basic auth, web UI, and MinIO S3 storage.
---

# Docker Registry

A self-hosted private Docker image registry with automatic HTTPS, basic authentication, a web UI, and S3-compatible storage via MinIO.

## Stack

| Component | Role |
|-----------|------|
| [Registry v3](https://github.com/distribution/distribution) | OCI-compliant image storage |
| [MinIO](https://min.io) | S3-compatible blob storage backend |
| [Caddy](https://caddyserver.com) | Reverse proxy, automatic TLS (Let's Encrypt) |
| [Joxit UI](https://github.com/Joxit/docker-registry-ui) | Web interface for browsing and managing images |

## Prerequisites

- Docker and Docker Compose
- A **domain name** with DNS pointing to this host
- Ports **80** and **443** open and reachable
- `bash` (WSL or Git Bash on Windows)

## Quick Start

### 1. Configure

```bash
cd registry
cp .env.example .env
```

Edit `.env` and set the required values:

```bash
REGISTRY_DOMAIN=registry.example.com
MINIO_ROOT_USER=your-minio-user
MINIO_ROOT_PASSWORD=your-strong-password
REGISTRY_USER=your-registry-username
REGISTRY_PASS=your-registry-password
```

### 2. Generate auth

```bash
chmod +x scripts/*.sh
./scripts/generate-auth.sh
```

### 3. Start

```bash
docker compose up -d
# or: make up
```

Caddy automatically obtains a Let's Encrypt certificate on the first request.

### 4. Verify

```bash
curl -u USER:PASS https://registry.example.com/v2/
# → 200 OK
```

Open `https://registry.example.com` in your browser to access the web UI.

## Push & Pull

```bash
# Login
docker login registry.example.com

# Push
docker tag myapp:latest registry.example.com/myapp:latest
docker push registry.example.com/myapp:latest

# Pull
docker pull registry.example.com/myapp:latest
```

## Local Development

::: info No domain? Use localhost
Set `REGISTRY_DOMAIN=localhost` in `.env`. Caddy will use its internal CA.
Install it with `make local-ca` so Docker and your browser trust the cert.
:::

## Available Overlays

| Overlay | Command | Purpose |
|---------|---------|---------|
| No UI | `make no-ui` | Caddy proxies directly to registry |
| Monitoring | `make monitoring-up` | Prometheus + Grafana |
| Cron | `make cron-up` | Scheduled GC + backups |
| MinIO Console | `make minio-console-up` | MinIO web UI |
| Rate Limiting | see `docker-compose.ratelimit.yml` | Per-IP request limits |

## Common Commands

```bash
make up          # Start all services
make down        # Stop all services
make logs        # Follow logs
make status      # Show service health
make auth        # Regenerate auth credentials
make gc          # Run garbage collection
make gc-dry      # Preview garbage collection
make backup      # Backup volumes
```

## Data Persistence

| Volume | Contents |
|--------|----------|
| `minio_data` | All image layers and manifests |
| `caddy_data` | TLS certificates (Let's Encrypt) |
| `caddy_config` | Caddy runtime configuration |

::: warning Backup before upgrades
Always run `make backup` before upgrading any component.
See the [Upgrade Guide](/registry/upgrade) for step-by-step instructions.
:::

## Registry v3 Notes

- **API**: OCI Distribution Spec — `/v2` endpoint, existing clients work unchanged
- **Config path**: `/etc/distribution/config.yml` (changed from v2's `/etc/docker/registry/config.yml`)
- **Removed drivers**: OSS and Swift storage are not available in v3
