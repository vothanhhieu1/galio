---
title: Upgrade Guide
description: Step-by-step instructions for upgrading Registry, MinIO, Caddy, and the UI.
---

# Upgrade Guide

All components are pinned by image tag in `docker-compose.yml`. Upgrading is a pull-and-restart.

::: danger Back up before every upgrade
```bash
make backup
```
See [Production Checklist → Backups](/registry/production#backups) for details.
:::

## Registry

**Release notes:** https://github.com/distribution/distribution/releases

```bash
# 1. Update the image tag in docker-compose.yml
#    registry:3.0.0  →  registry:<new-version>

# 2. Pull and restart
cd registry
docker compose pull registry
docker compose up -d registry

# 3. Verify
curl -u USER:PASS https://registry.example.com/v2/
```

::: warning Breaking changes in v3
- Config path changed: `/etc/distribution/config.yml` (was `/etc/docker/registry/config.yml`)
- Update `config/registry-config.yml.template` if storage driver options change
:::

## MinIO

**Server releases:** https://github.com/minio/minio/releases
**MC releases:** https://github.com/minio/mc/releases

::: warning Independent release schedules
`minio/minio` and `minio/mc` have **separate** release tags. Update them independently — do not copy the same tag to both services.
:::

```bash
# 1. Update BOTH tags in docker-compose.yml separately:
#    minio/minio:RELEASE.<old>  →  minio/minio:RELEASE.<new>
#    minio/mc:RELEASE.<old>     →  minio/mc:RELEASE.<new>

# 2. Pull and restart
cd registry
docker compose pull minio
docker compose up -d minio
```

## Caddy

**Release notes:** https://github.com/caddyserver/caddy/releases

```bash
# 1. Update the image tag in docker-compose.yml
cd registry
docker compose pull caddy
docker compose up -d caddy
```

**If using the rate-limit overlay** — rebuild the custom image:

```bash
docker compose -f docker-compose.yml -f docker-compose.ratelimit.yml build --no-cache caddy
docker compose -f docker-compose.yml -f docker-compose.ratelimit.yml up -d caddy
```

## Registry UI (Joxit)

**Release notes:** https://github.com/Joxit/docker-registry-ui/releases

```bash
# 1. Update the tag in docker-compose.yml
#    joxit/docker-registry-ui:2.5.0  →  joxit/docker-registry-ui:<new>

cd registry
docker compose pull registry-ui
docker compose up -d registry-ui
```

## Rollback

If a component fails after upgrading:

```bash
# 1. Stop all services
cd registry && docker compose down

# 2. Restore volumes from backup
docker run --rm \
  -v registry_minio_data:/data \
  -v $(pwd)/backups:/backup \
  alpine tar xzf /backup/minio-<DATE>.tar.gz -C /data

docker run --rm \
  -v registry_caddy_data:/data \
  -v $(pwd)/backups:/backup \
  alpine tar xzf /backup/caddy-<DATE>.tar.gz -C /data

# 3. Revert the image tag in docker-compose.yml

# 4. Start
docker compose up -d
```

::: tip Find your backup date
```bash
ls -lh registry/backups/
```
:::
