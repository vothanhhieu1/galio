---
title: Garbage Collection
description: How to run garbage collection to reclaim storage from deleted image tags.
---

# Garbage Collection

Garbage collection (GC) removes orphaned blobs from MinIO storage after tags have been deleted via the Registry API.

## How It Works

The registry uses **content-addressable storage** — image layers are stored once and referenced by manifests. When you delete a tag, the manifest reference is removed but the underlying blobs remain until GC sweeps them.

GC runs in two phases:

1. **Mark** — scans all manifests and builds the set of blobs to keep
2. **Sweep** — deletes every blob not in the mark set

::: warning Registry must be stopped during GC
Concurrent writes during GC can corrupt images. The `garbage-collect.sh` script stops the registry automatically before running and restarts it after (or on failure via trap).
:::

## Running GC

**Preview (dry-run)** — shows what would be deleted without making changes. The registry stays running.

```bash
./scripts/garbage-collect.sh --dry-run
# or: make gc-dry
```

**Run GC** — stops registry, reclaims storage, restarts registry.

```bash
./scripts/garbage-collect.sh
# or: make gc
```

::: tip Delete tags first
GC only removes blobs with no manifest references. Always run [retention](/registry/retention-rules) before GC to delete unwanted tags first.
:::

## Automated Schedule

Use the cron overlay for hands-free maintenance. The default schedule in `config/crontab`:

| Time (UTC) | Job |
|------------|-----|
| Sunday 01:00 | Backup volumes |
| Sunday 02:00 | Tag retention (edit to add repos) |
| Sunday 03:00 | Garbage collection |

Enable the schedule:

```bash
make cron-up
```

Or add to host crontab manually:

```bash
# crontab -e
0 3 * * 0 cd /path/to/infra/registry && ./scripts/garbage-collect.sh >> /var/log/registry-gc.log 2>&1
```

## Storage Comparison: Registry v3 vs Harbor

| Feature | Registry v3 + scripts | Harbor |
|---------|----------------------|--------|
| Orphaned blob removal | ✅ `garbage-collect.sh` | ✅ Built-in |
| Keep last N tags | ✅ `retention-policy.sh` | ✅ Built-in |
| Date-based deletion | ❌ Custom logic needed | ✅ Built-in |
| Excluded tags | ✅ `--exclude` param | ✅ Built-in |
| Web UI for retention | ❌ | ✅ |
