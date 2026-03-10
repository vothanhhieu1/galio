# Garbage Collection & Retention Rules

Based on the [official Docker Registry garbage collection docs](https://docs.docker.com/registry/garbage-collection/).

## About Garbage Collection

Garbage collection is the process of removing **blobs** from storage when they are no longer referenced by a manifest. Blobs include both layers and manifests.

- **Content-addressable storage**: Layers are stored once and referred to by manifests. As long as a layer is referenced by one manifest, it cannot be garbage collected.
- **Delete via API first**: Manifests and layers must be [deleted via the Registry API](https://docs.docker.com/registry/spec/api/#deleting-an-image) before they become eligible for GC. Deleting a tag removes the manifest reference; GC then removes orphaned blobs.
- **Two phases**: (1) **Mark** – scan manifests, build set of blobs to keep; (2) **Sweep** – delete blobs not in the mark set.
- **Stop-the-world**: The registry must be in **read-only mode or stopped** during GC. Uploads during GC can corrupt images.

## Run Garbage Collection

### Manual

```bash
cd registry
./scripts/garbage-collect.sh
```

### Dry run (preview only)

```bash
./scripts/garbage-collect.sh --dry-run
```

Prints mark/sweep progress without deleting. Use to see "blobs eligible for deletion".

### What the script does

1. Stops the registry (required per [official docs](https://docs.docker.com/registry/garbage-collection/))
2. Runs `registry garbage-collect [--dry-run] --delete-untagged /path/to/config.yml`
3. Restarts the registry

`--delete-untagged` (v2.7.0+) removes manifests that have no tags.

---

## Schedule (Cron)

Run GC weekly (e.g. Sunday 3 AM):

```bash
# crontab -e
0 3 * * 0 cd /path/to/infra/registry && ./scripts/garbage-collect.sh >> /var/log/registry-gc.log 2>&1
```

---

## Retention Rules (Tag cleanup)

The registry has no built-in retention. To implement rules like "keep only last 10 tags" or "delete tags older than 90 days":

### Option 1: Manual via API

Delete old tags via Registry API, then run GC:

```bash
# List tags: GET /v2/<name>/tags/list
# Delete manifest: DELETE /v2/<name>/manifests/<digest>
# Then: ./scripts/garbage-collect.sh
```

### Option 2: Retention script

```bash
# Keep last 10 tags for 'myapp', never delete 'latest' or 'main'
./scripts/retention-policy.sh myapp 10 "latest,main"

# Then run GC to reclaim space
./scripts/garbage-collect.sh
```

Set `REGISTRY_USER` and `REGISTRY_PASS` in `.env` (same as generate-auth.sh credentials).

See [Retention Rules](/registry/retention-rules) for full rules documentation.

### Option 3: Harbor

For built-in tag retention policies, use [Harbor](https://goharbor.io/) instead of Registry v3.

---

## Rules reference

| Rule type | Registry v3 | Harbor |
|-----------|-------------|--------|
| Delete orphaned blobs | ✅ `garbage-collect.sh` | ✅ Built-in |
| Keep last N tags | ❌ Custom script | ✅ Tag retention |
| Delete tags older than N days | ❌ Custom script | ✅ Tag retention |
| Exclude tags (e.g. `latest`) | ❌ Custom script | ✅ Tag retention |

---

## Config Format

Per the [official docs](https://docs.docker.com/registry/garbage-collection/), the config must specify storage. For filesystem:

```yaml
version: 0.1
storage:
  filesystem:
    rootdirectory: /registry/data
```

This setup uses S3 (MinIO); see `config/registry-config.yml.template` for the S3 equivalent.

## Important

- **Stop registry**: GC must run while the registry is stopped or read-only to avoid corruption ([official docs](https://docs.docker.com/registry/garbage-collection/))
- **Delete tags first**: GC only removes blobs after manifests are deleted via API
- **S3/MinIO**: GC works with S3 storage (MinIO)
