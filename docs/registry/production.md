---
title: Production Checklist
description: Security, reliability, monitoring, and backup checklist for running the registry in production.
---

# Production Checklist

Complete these steps before exposing the registry to production traffic.

## Security

::: danger Change default credentials
The compose file requires `MINIO_ROOT_USER` and `MINIO_ROOT_PASSWORD` in `.env` and will **refuse to start** without them. Never reuse the example values.
:::

| Item | Action |
|------|--------|
| **MinIO credentials** | Strong `MINIO_ROOT_USER` + `MINIO_ROOT_PASSWORD` in `.env` |
| **Registry auth** | Strong password via `./scripts/generate-auth.sh` (12+ chars) |
| **TLS** | Valid DNS for `REGISTRY_DOMAIN` — Caddy handles certs automatically |
| **Secrets storage** | Keep `.env` out of version control; use a secrets manager for team environments |
| **Rate limiting** | Enable `docker-compose.ratelimit.yml` to protect against brute-force and runaway CI |

## Reliability

| Item | Status |
|------|--------|
| **Health checks** | Enabled on all services — Compose restarts unhealthy containers |
| **Resource limits** | Configured under `deploy.resources` in `docker-compose.yml` |
| **Restart policy** | `unless-stopped` on all services |
| **Tag retention** | Configure `config/crontab`, then run `make cron-up` |

## Backups

::: tip Automate with the cron overlay
The cron overlay runs backups every Sunday at 01:00 UTC before GC. Start it with `make cron-up`.
:::

Run manually at any time:

```bash
make backup
```

Backups are saved to `registry/backups/` by default. Archives older than 7 days are pruned automatically.

**Manual backup commands:**

```bash
# Image layers (MinIO)
docker run --rm \
  -v registry_minio_data:/data:ro \
  -v $(pwd)/backup:/backup \
  alpine tar czf /backup/minio-$(date +%Y%m%d).tar.gz -C /data .

# TLS certificates (Caddy)
docker run --rm \
  -v registry_caddy_data:/data:ro \
  -v $(pwd)/backup:/backup \
  alpine tar czf /backup/caddy-$(date +%Y%m%d).tar.gz -C /data .
```

## Monitoring

Start the monitoring overlay:

```bash
make monitoring-up
```

| Dashboard | URL |
|-----------|-----|
| Prometheus | `http://localhost:9090` |
| Grafana | `http://localhost:3000` — login: `admin` / `GRAFANA_PASSWORD` |

::: info Datasource auto-provisioned
Prometheus is automatically added as the default Grafana datasource. Go to **Explore** and query `registry_*` metrics to get started.
:::

**Recommended alerts:**

| Condition | Query |
|-----------|-------|
| Registry down | `up{job="docker-registry"} == 0` |
| MinIO down | `up{job="minio"} == 0` |
| High push error rate | Registry 5xx sustained for > 5 min |
| Storage capacity | MinIO volume nearing limit |

## High Availability

::: warning Requires infrastructure changes
The default setup is single-node. HA deployments require the changes below.
:::

| Component | HA Strategy |
|-----------|-------------|
| **Registry** | Multiple replicas behind a load balancer with shared S3 (MinIO distributed or AWS S3) |
| **MinIO** | [Distributed mode](https://min.io/docs/minio/linux/operations/concepts.html) with erasure coding |
| **Caddy** | Multiple replicas with shared cert storage (Redis or distributed filesystem) |

## Vulnerability Scanning

| Tool | Usage |
|------|-------|
| [Trivy](https://trivy.dev) | `trivy image myapp:latest` as a CI step before push |
| [Docker Scout](https://docs.docker.com/scout/) | CLI and Docker Hub integration |
| [Harbor](https://goharbor.io) | Full registry replacement with built-in Trivy + retention policies |
