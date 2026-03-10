# Retention Rules

Documentation for tag retention rules and how to apply them.

## Overview

The Registry v3 does not have built-in retention. Use `retention-policy.sh` to enforce rules such as "keep last N tags" and "never delete tags X, Y".

## Rule Types

| Rule | Parameter | Description |
|------|-----------|-------------|
| **Keep last N** | `keep_count` | Keep the N most recent tags (by name sort); delete the rest |
| **Exclude tags** | `exclude_tags` | Never delete these tags (e.g. `latest`, `main`) |

## Usage

```bash
./scripts/retention-policy.sh <repo> <keep_count> [exclude_tags]
```

| Argument | Required | Description |
|----------|----------|-------------|
| `repo` | Yes | Repository name (e.g. `myapp`, `frontend`) |
| `keep_count` | Yes | Number of tags to keep |
| `exclude_tags` | No | Comma-separated tags to never delete (default: `latest`) |

## Examples

### Production: keep n and n-1

```bash
./scripts/retention-policy.sh myapp 2 "latest"
```

Keeps the current version (n) and the previous version (n-1) for rollback. Deletes older tags. Use `keep_count=2` for production workloads.

### Keep last 10 tags

```bash
./scripts/retention-policy.sh myapp 10
```

Keeps the 10 most recent tags (by name). Deletes older tags. `latest` is excluded by default.

### Keep last 5, exclude multiple tags

```bash
./scripts/retention-policy.sh myapp 5 "latest,main,stable"
```

Keeps 5 tags and never deletes `latest`, `main`, or `stable`.

### Keep all (no exclusions)

```bash
./scripts/retention-policy.sh myapp 10 ""
```

Keeps 10 tags. `latest` is not excluded when you pass an empty string.

### Apply to multiple repos

```bash
./scripts/retention-policy.sh myapp 10 "latest,main"
./scripts/retention-policy.sh frontend 5 "latest"
./scripts/retention-policy.sh backend 3 "latest"
```

### Then run garbage collection

```bash
./scripts/garbage-collect.sh
```

Retention only deletes tags. Run GC to reclaim disk space from orphaned blobs.

## How "Keep Last N" Works

1. **List tags**: Fetches all tags for the repo from the Registry API.
2. **Sort**: Sorts tags by name (`sort -rV`), e.g. `v1.2.3` > `v1.2.2` > `latest`.
3. **Exclude**: Skips tags in the exclude list.
4. **Keep**: Keeps the first N tags.
5. **Delete**: Deletes the rest via the Registry API.

**Note**: Tag ordering is by **name**, not by push date. For semantic versions (`v1.0.0`, `v1.0.1`), this usually matches "newest first". For other naming schemes, results may vary.

## Prerequisites

1. **`.env`** with:
   ```
   REGISTRY_DOMAIN=registry.example.com
   REGISTRY_USER=your-username
   REGISTRY_PASS=your-password
   ```

2. **`jq`** installed (for parsing tags from the API).

3. **Registry** running and reachable.

## Schedule (Cron)

```bash
# Production: keep n and n-1 (every Sunday at 2 AM)
0 2 * * 0 cd /path/to/registry && ./scripts/retention-policy.sh myapp 2 "latest"

# Apply retention rules every Sunday at 2 AM
0 2 * * 0 cd /path/to/registry && ./scripts/retention-policy.sh myapp 10 "latest,main"

# Run garbage collection at 3 AM (after retention)
0 3 * * 0 cd /path/to/registry && ./scripts/garbage-collect.sh
```

## Limitations

| Limitation | Description |
|------------|-------------|
| **One repo per run** | Run the script once per repo or wrap in a loop |
| **Name-based ordering** | "Last N" is by tag name, not push date |
| **No date-based rules** | "Delete older than 90 days" requires custom logic |
| **No wildcards** | Use `*` for repo name is not supported |

## Alternative: Harbor

For built-in retention policies (date-based, tag patterns, etc.), use [Harbor](../harbor/README.md).
