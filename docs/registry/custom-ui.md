---
title: Custom UI
description: Build your own registry UI using the OCI Distribution API v2.
---

# Custom UI

Build your own frontend against the Registry's OCI Distribution API v2.

## Start Registry Without Built-in UI

```bash
docker compose -f docker-compose.yml -f docker-compose.ui.none.yml up -d
# or: make no-ui
```

The registry is then accessible directly at `https://registry.example.com`.

## Authentication

All API requests require HTTP Basic auth:

```
Authorization: Basic <base64(username:password)>
```

```bash
# Generate the header value
echo -n "user:password" | base64
```

## API Reference

Base URL: `https://registry.example.com/v2`

### Check API version

```http
GET /v2/
```

Returns `200 OK` when the registry is reachable and authenticated.

---

### List repositories

```http
GET /v2/_catalog?n=100&last=<last-repo>
```

```json
{ "repositories": ["myapp", "nginx", "frontend"] }
```

| Parameter | Description |
|-----------|-------------|
| `n` | Page size (default 100, max 1000) |
| `last` | Pagination cursor — last repo name from previous response |

---

### List tags

```http
GET /v2/<name>/tags/list?n=100&last=<last-tag>
```

```json
{ "name": "myapp", "tags": ["latest", "v1.0.0", "v1.1.0"] }
```

---

### Get manifest

```http
GET /v2/<name>/manifests/<reference>
```

`<reference>` is a tag name or a digest (`sha256:abc123...`).

**Required headers:**

```http
Accept: application/vnd.docker.distribution.manifest.v2+json
Accept: application/vnd.oci.image.manifest.v1+json
```

The response includes a `Docker-Content-Digest` header with the manifest digest.

---

### Delete image

```http
DELETE /v2/<name>/manifests/<digest>
```

::: warning Digest, not tag
You must delete by digest, not by tag name. First fetch the manifest to get the digest from the response header, then delete by digest.
:::

```bash
# 1. Get digest
DIGEST=$(curl -sI \
  -H "Accept: application/vnd.docker.distribution.manifest.v2+json" \
  -u user:pass \
  https://registry.example.com/v2/myapp/manifests/latest \
  | grep -i Docker-Content-Digest | awk '{print $2}' | tr -d '\r')

# 2. Delete
curl -X DELETE -u user:pass \
  "https://registry.example.com/v2/myapp/manifests/$DIGEST"
```

---

## CORS Configuration

If your UI runs on a different origin, configure CORS in `docker-compose.yml`:

```yaml
environment:
  REGISTRY_HTTP_HEADERS_Access-Control-Allow-Origin: '["https://ui.example.com"]'
  REGISTRY_HTTP_HEADERS_Access-Control-Allow-Methods: '["GET","POST","PUT","DELETE","OPTIONS"]'
  REGISTRY_HTTP_HEADERS_Access-Control-Allow-Headers: '["Authorization","Content-Type"]'
  REGISTRY_HTTP_HEADERS_Access-Control-Allow-Credentials: '["true"]'
```

## JavaScript Example

```javascript
const REGISTRY = 'https://registry.example.com'
const AUTH = 'Basic ' + btoa('user:password')

// List repositories
const res = await fetch(`${REGISTRY}/v2/_catalog`, {
  headers: { Authorization: AUTH }
})
const { repositories } = await res.json()

// List tags for a repo
const tags = await fetch(`${REGISTRY}/v2/myapp/tags/list`, {
  headers: { Authorization: AUTH }
}).then(r => r.json())
```

## Connecting Your UI to the Registry

Mount your UI as a Docker service and configure it to proxy `/v2/` requests to `http://registry:5000`:

```yaml
# docker-compose.override.yml
services:
  registry-ui:
    image: your-custom-ui:latest
    environment:
      REGISTRY_URL: http://registry:5000
    networks:
      - registry-net
```

Caddy will serve your UI at `https://registry.example.com` and proxy Docker API calls through the Joxit nginx (or directly to the registry in no-UI mode).
