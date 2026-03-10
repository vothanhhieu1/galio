# Production Checklist

Steps to make your registry production-ready.

## Security

| Task | Action |
|------|--------|
| **Change MinIO credentials** | Set `MINIO_ROOT_USER` and `MINIO_ROOT_PASSWORD` in `.env` (never use minioadmin/minioadmin) |
| **Strong registry auth** | Use strong passwords in `generate-auth.sh`; consider LDAP/OIDC via Harbor for enterprise |
| **TLS** | Already using Let's Encrypt – ensure `REGISTRY_DOMAIN` has valid DNS |
| **Secrets** | Store `.env` securely; use secrets manager (e.g. Docker secrets) for sensitive data |

## Reliability

| Task | Action |
|------|--------|
| **Health checks** | Enabled in docker-compose (registry, minio, caddy) |
| **Resource limits** | Set `deploy.resources` to prevent runaway usage |
| **Backups** | Backup MinIO data (`minio_data` volume) and Caddy certs (`caddy_data`) |
| **Restart policy** | `unless-stopped` (already set) |
| **Tag retention** | Prod (n and n-1) and nonprod (last only) by tag: `./scripts/retention-policy.sh <repo> 2 1 "v*" "dev-*,staging-*,pr-*" "latest"` – see [Retention Rules](/registry/retention-rules) |

## Monitoring

| Task | Action |
|------|--------|
| **Logs** | `docker compose logs -f` or ship to centralized logging (Loki, ELK) |
| **Metrics** | Registry exposes `/metrics`; add Prometheus scraping |
| **Alerts** | Alert on registry/minio down, disk usage, failed pushes |

## Backup

```bash
# Backup MinIO data
docker run --rm -v registry_minio_data:/data -v $(pwd)/backup:/backup alpine tar czf /backup/minio-$(date +%Y%m%d).tar.gz -C /data .

# Backup Caddy certs (Let's Encrypt)
docker run --rm -v registry_caddy_data:/data -v $(pwd)/backup:/backup alpine tar czf /backup/caddy-$(date +%Y%m%d).tar.gz -C /data .
```

## Optional: Vulnerability Scanning

For image scanning, consider:
- **Harbor** – built-in Trivy scanning
- **Trivy** – run as CI step before push
- **Docker Scout** – Docker Hub / Scout CLI

## Optional: High Availability

- **Registry**: Run multiple replicas behind a load balancer; use shared S3 (MinIO distributed or AWS S3)
- **MinIO**: Use [MinIO Distributed](https://min.io/docs/minio/linux/operations/concepts.html) for HA
- **Caddy**: Use multiple replicas with shared cert storage
