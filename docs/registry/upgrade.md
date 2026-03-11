# Upgrade Guide

All components are pinned by image tag in `docker-compose.yml`. Upgrading is a pull-and-restart.

## Before You Upgrade

1. **Backup first** — always back up volumes before any upgrade:
   ```bash
   make backup
   # or:
   cd registry && ./scripts/backup.sh
   ```
2. **Read release notes** for breaking changes (links below)
3. **Test in staging** before upgrading production

---

## Registry (distribution/distribution)

Release notes: https://github.com/distribution/distribution/releases

```bash
# 1. Update image tag in docker-compose.yml
#    registry:3.0.0  →  registry:<new-version>

# 2. Pull and restart
cd registry
docker compose pull registry
docker compose up -d registry

# 3. Verify
curl -u USER:PASS https://registry.example.com/v2/
```

**Breaking changes to watch for:**
- Config path changed in v3: `/etc/distribution/config.yml` (not `/etc/docker/registry/config.yml`)
- Update `registry-config.yml.template` if storage driver options change

---

## MinIO

Release notes: https://github.com/minio/minio/releases
MC release notes: https://github.com/minio/mc/releases

> MinIO server and MC (`minio/mc`) have **independent** release schedules — update both tags separately.

```bash
# 1. Update both image tags in docker-compose.yml:
#    minio/minio:RELEASE.<old>  →  minio/minio:RELEASE.<new>
#    minio/mc:RELEASE.<old>     →  minio/mc:RELEASE.<new>

# 2. Pull and restart
cd registry
docker compose pull minio
docker compose up -d minio
```

MinIO is backward-compatible within the same major version. Check release notes for any config or API changes before upgrading across major versions.

---

## Caddy

Release notes: https://github.com/caddyserver/caddy/releases

```bash
# 1. Update image tag in docker-compose.yml
#    caddy:2-alpine  (or pin to caddy:2.x.x-alpine)

cd registry
docker compose pull caddy
docker compose up -d caddy
```

If using the rate-limit overlay (`docker-compose.ratelimit.yml`), rebuild the custom Caddy image:
```bash
docker compose -f docker-compose.yml -f docker-compose.ratelimit.yml build caddy
docker compose -f docker-compose.yml -f docker-compose.ratelimit.yml up -d caddy
```

---

## Registry UI (Joxit)

Release notes: https://github.com/Joxit/docker-registry-ui/releases

```bash
# 1. Update tag in docker-compose.yml
#    joxit/docker-registry-ui:2.5.0  →  joxit/docker-registry-ui:<new>

cd registry
docker compose pull registry-ui
docker compose up -d registry-ui
```

---

## Rollback

If something goes wrong after upgrading, restore from backup:

```bash
# Stop services
cd registry && docker compose down

# Restore minio_data
docker run --rm \
  -v registry_minio_data:/data \
  -v ./backups:/backup \
  alpine tar xzf /backup/minio-<DATE>.tar.gz -C /data

# Restore caddy_data
docker run --rm \
  -v registry_caddy_data:/data \
  -v ./backups:/backup \
  alpine tar xzf /backup/caddy-<DATE>.tar.gz -C /data

# Revert image tag in docker-compose.yml, then restart
docker compose up -d
```
