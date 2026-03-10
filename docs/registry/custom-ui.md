# Building a Custom Registry UI

Use the registry without Joxit/Quiq and build your own UI. The registry exposes the OCI Distribution API (v2).

## Run Registry Without Pre-built UI

```bash
cd registry
docker compose -f docker-compose.yml -f docker-compose.ui.none.yml up -d
```

- **URL**: `https://registry.example.com` (or `https://localhost` for dev)
- **Auth**: Basic auth (same credentials from `generate-auth.sh`)

## Registry API v2 Reference

Base path: `/v2`

### List repositories (catalog)

```
GET /v2/_catalog
```

**Response:**
```json
{
  "repositories": ["myapp", "nginx"]
}
```

**Query params:**
- `n` – limit (default 100, max 1000)
- `last` – pagination, last repo name from previous response

---

### List tags for a repository

```
GET /v2/<name>/tags/list
```

**Example:** `GET /v2/myapp/tags/list`

**Response:**
```json
{
  "name": "myapp",
  "tags": ["latest", "v1.0"]
}
```

**Query params:**
- `n` – limit
- `last` – pagination

---

### Get manifest

```
GET /v2/<name>/manifests/<reference>
```

**Headers:**
- `Accept: application/vnd.docker.distribution.manifest.v2+json`
- `Accept: application/vnd.oci.image.manifest.v1+json`

**Reference:** tag name or digest (e.g. `sha256:abc123...`)

---

### Delete manifest (requires `REGISTRY_STORAGE_DELETE_ENABLED=true`)

```
DELETE /v2/<name>/manifests/<digest>
```

**Headers:**
- `Accept: application/vnd.docker.distribution.manifest.v2+json` (to get digest from GET)

---

### Check API version

```
GET /v2/
```

**Response:** `200 OK` (empty body)

---

## Authentication

All requests require Basic auth:

```
Authorization: Basic <base64(username:password)>
```

Or use `docker login registry.example.com` and reuse the stored credentials.

---

## CORS

If your UI runs on a different origin (e.g. `https://ui.example.com`), configure CORS on the registry. Add to registry environment in `docker-compose.yml`:

```yaml
REGISTRY_HTTP_HEADERS_Access-Control-Allow-Origin: '["https://ui.example.com"]'
REGISTRY_HTTP_HEADERS_Access-Control-Allow-Methods: '["GET","POST","PUT","DELETE","OPTIONS"]'
REGISTRY_HTTP_HEADERS_Access-Control-Allow-Headers: '["Authorization","Content-Type"]'
REGISTRY_HTTP_HEADERS_Access-Control-Allow-Credentials: '["true"]'
```

---

## Example: Fetch catalog (JavaScript)

```javascript
const response = await fetch('https://registry.example.com/v2/_catalog', {
  credentials: 'include',  // send cookies/auth
  headers: {
    'Authorization': 'Basic ' + btoa('user:password')
  }
});
const { repositories } = await response.json();
```

---

## Example: Fetch tags (curl)

```bash
curl -u user:password https://registry.example.com/v2/myapp/tags/list
```
