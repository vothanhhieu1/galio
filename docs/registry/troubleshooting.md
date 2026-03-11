# Troubleshooting

## Caddy cannot obtain a Let's Encrypt certificate

**Symptoms:** Caddy logs show ACME errors; browser shows "certificate invalid".

**Checklist:**
1. DNS for `REGISTRY_DOMAIN` points to this host — verify with `dig +short your-domain`
2. Port **80** is open and reachable (ACME HTTP-01 challenge)
3. Let's Encrypt rate limits not hit — check [crt.sh](https://crt.sh) for recent issuance

**Fix — temporary staging cert** (avoids rate limits while debugging):
```
# Add to top of Caddyfile
{
  acme_ca https://acme-staging-v02.api.letsencrypt.org/directory
}
```
Remove this block once the real cert is working.

---

## docker login / push fails with 401 Unauthorized

```bash
# Regenerate auth
cd registry
./scripts/generate-auth.sh -f
docker compose restart caddy

# Re-login
docker login registry.example.com
```

If using CI/CD, confirm `REGISTRY_USERNAME` and `REGISTRY_PASSWORD` secrets are set correctly.

---

## Push fails with 500 Internal Server Error

Usually MinIO is not reachable or not healthy.

```bash
# Check all service health
docker compose ps

# Check MinIO logs
docker compose logs minio

# Manually check MinIO health
docker exec registry-minio curl -sf http://localhost:9000/minio/health/live && echo OK
```

If MinIO is healthy but registry still errors, check the registry logs:
```bash
docker compose logs registry
```

---

## GC runs but disk space is not reclaimed

GC only removes blobs that have **no manifest references**. You must delete tags via the API first.

```bash
# Preview what retention would delete
DRY_RUN=1 ./scripts/retention-policy.sh myapp 10

# Apply retention (actually deletes tags)
./scripts/retention-policy.sh myapp 10

# Now run GC to reclaim blobs
./scripts/garbage-collect.sh
```

---

## Registry UI shows no images

1. Check `REGISTRY_DOMAIN` in `.env` exactly matches your domain (no trailing slash)
2. Confirm `REGISTRY_URL` is reachable from your browser — open DevTools → Network to see `/v2/_catalog` errors
3. Verify the registry is running: `curl -u USER:PASS https://registry.example.com/v2/_catalog`

---

## localhost: browser rejects certificate

Caddy uses its internal CA for localhost. Install it with:

```bash
make local-ca
# or:
cd registry && ./scripts/setup-local-ca.sh
```

Then restart the Docker daemon and re-login:
```bash
docker login localhost
```

---

## minio-init fails to start

If `minio-init` exits with `MinIO did not become ready after 30s`, MinIO itself is unhealthy.

```bash
docker compose logs minio
docker compose restart minio
# Wait for minio to pass healthcheck, then:
docker compose restart minio-init
```

---

## Cron container exits immediately

Check the cron container logs:
```bash
docker compose -f docker-compose.yml -f docker-compose.cron.yml logs registry-cron
```

Common cause: `config/crontab` syntax error. Validate with `crontab -l` after editing.
