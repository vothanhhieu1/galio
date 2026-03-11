---
title: Troubleshooting
description: Solutions for common registry issues — TLS, auth, push failures, storage, and more.
---

# Troubleshooting

## Caddy cannot obtain a Let's Encrypt certificate

**Symptoms:** Browser shows "certificate invalid"; Caddy logs show ACME challenge errors.

**Checklist:**

```bash
# 1. Verify DNS propagation
dig +short registry.example.com

# 2. Verify port 80 is reachable (required for ACME HTTP-01 challenge)
curl -I http://registry.example.com

# 3. Check Caddy logs
docker compose logs caddy | grep -i acme
```

**Rate limit hit?** Check recent issuance at [crt.sh](https://crt.sh/?q=registry.example.com).
Use Let's Encrypt staging to debug without consuming rate limits:

```
# Add to the top of caddy/Caddyfile
{
  acme_ca https://acme-staging-v02.api.letsencrypt.org/directory
}
```

Remove this block once the real cert works.

---

## Push / pull fails with 401 Unauthorized

```bash
# Regenerate auth credentials
cd registry
./scripts/generate-auth.sh -f
docker compose restart caddy

# Re-login
docker login registry.example.com
```

::: tip CI/CD 401 errors
Confirm `REGISTRY_USERNAME` and `REGISTRY_PASSWORD` secrets are set correctly in your CI/CD platform and that the registry domain variable matches exactly.
:::

---

## Push fails with 500 Internal Server Error

Usually MinIO is down or not healthy.

```bash
# Check all services
docker compose ps

# Check MinIO directly
docker exec registry-minio curl -sf http://localhost:9000/minio/health/live && echo "MinIO OK"

# Check MinIO logs
docker compose logs minio

# Check registry logs
docker compose logs registry
```

If MinIO is healthy but errors continue, check for S3 credential mismatch between the registry and MinIO environment variables.

---

## GC runs but disk space is not reclaimed

::: warning Delete tags before GC
GC only removes blobs with no manifest references. Running GC without deleting tags first will reclaim nothing.
:::

```bash
# 1. Preview what retention would delete
DRY_RUN=1 ./scripts/retention-policy.sh myapp 10

# 2. Apply retention
./scripts/retention-policy.sh myapp 10

# 3. Then run GC
./scripts/garbage-collect.sh
```

---

## Registry UI shows no images

1. Check `REGISTRY_DOMAIN` in `.env` matches your domain exactly (no trailing slash, correct protocol)
2. Open DevTools → Network tab — look for `/v2/_catalog` errors
3. Verify the registry responds directly:

```bash
curl -u USER:PASS https://registry.example.com/v2/_catalog
```

---

## localhost: browser or Docker rejects the certificate

Caddy uses its internal CA for localhost (not Let's Encrypt). Install and trust it:

```bash
make local-ca
# Equivalent: cd registry && ./scripts/setup-local-ca.sh
```

Then restart the Docker daemon and log in:

```bash
# systemd
sudo systemctl restart docker

# WSL without systemd
sudo /usr/local/bin/start-docker.sh

docker login localhost
```

---

## minio-init fails to start

**Symptom:** `minio-init` exits with `MinIO did not become ready after 30s`.

```bash
# Check MinIO health
docker compose logs minio
docker compose ps

# Restart MinIO and let it pass the healthcheck before minio-init retries
docker compose restart minio
docker compose start minio-init
```

---

## Cron container exits immediately

```bash
docker compose -f docker-compose.yml -f docker-compose.cron.yml logs registry-cron
```

**Common cause:** Syntax error in `config/crontab`.
Validate the file locally:

```bash
crontab config/crontab && crontab -r
```

---

## Checking service health

```bash
# All service statuses
docker compose ps

# Follow all logs
docker compose logs -f

# Individual service logs
docker compose logs registry
docker compose logs minio
docker compose logs caddy
```
