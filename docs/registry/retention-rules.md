# Retention Rules

Documentation for tag retention rules and how to apply them.

## Overview

The Registry v3 does not have built-in retention. Use `retention-policy.sh` to enforce rules such as "keep last N tags" and "never delete tags X, Y".

## Rule Types

| Rule | Parameter | Description |
|------|-----------|-------------|
| **Keep last N** | `keep_count` | Keep the N most recent tags (by name sort); delete the rest |
| **Environment by tag** | `prod_pattern`, `nonprod_pattern` | Production vs non-production defined by tag pattern; different keep counts per group |
| **Exclude tags** | `exclude_tags` | Never delete these tags (e.g. `latest`, `main`) |

## Usage

**Simple mode** (single keep count for all tags):

```bash
./scripts/retention-policy.sh <repo> <keep_count> [exclude_tags]
```

**Tag-pattern mode** (production vs non-production by image tag):

```bash
./scripts/retention-policy.sh <repo> <prod_keep> <nonprod_keep> <prod_pattern> <nonprod_pattern> [exclude_tags]
```

| Argument | Required | Description |
|----------|----------|-------------|
| `repo` | Yes | Repository name (e.g. `myapp`, `frontend`) |
| `keep_count` / `prod_keep` | Yes | Tags to keep (simple: all; pattern: production tags) |
| `nonprod_keep` | Pattern only | Tags to keep for non-production (e.g. `1`) |
| `prod_pattern` | Pattern only | Glob patterns for production tags (e.g. `v*`, `release-*`) |
| `nonprod_pattern` | Pattern only | Glob patterns for non-production tags (e.g. `dev-*`, `staging-*`, `pr-*`) |
| `exclude_tags` | No | Comma-separated tags to never delete (default: `latest`) |

## Examples

### Production and non-production by tag pattern

```bash
./scripts/retention-policy.sh myapp 2 1 "v*" "dev-*,staging-*,pr-*" "latest"
```

- **Production tags** (e.g. `v1.2.3`, `v1.2.2`): keep n and n-1 (2 tags)
- **Non-production tags** (e.g. `dev-abc123`, `staging-xyz`, `pr-42`): keep last only (1 tag)
- **Unmatched tags**: treated as non-production (keep 1)

Use tag naming to distinguish environments: semantic versions (`v*`) for production, prefixes (`dev-*`, `staging-*`, `pr-*`) for non-production.

### Production: keep n and n-1 (simple mode)

```bash
./scripts/retention-policy.sh myapp 2 "latest"
```

Keeps the 2 most recent tags for rollback. Use when all tags in the repo are production.

### Non-production: keep last only (simple mode)

```bash
./scripts/retention-policy.sh myapp 1 "latest"
```

Keeps only the most recent tag. Use when the repo has only non-production tags.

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

## How It Works

**Simple mode:**
1. **List tags**: Fetches all tags for the repo from the Registry API.
2. **Sort**: Sorts tags by name (`sort -rV`), e.g. `v1.2.3` > `v1.2.2` > `latest`.
3. **Exclude**: Skips tags in the exclude list.
4. **Keep**: Keeps the first N tags.
5. **Delete**: Deletes the rest via the Registry API.

**Tag-pattern mode:**
1. **List tags**: Fetches all tags for the repo.
2. **Classify**: Splits tags into production (matches `prod_pattern`) and non-production (matches `nonprod_pattern`). Unmatched tags are treated as non-production.
3. **Keep per group**: Keeps the N newest production tags and M newest non-production tags (each group sorted by name).
4. **Delete**: Deletes the rest via the Registry API.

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
# Production + non-production by tag (every Sunday at 2 AM)
0 2 * * 0 cd /path/to/registry && ./scripts/retention-policy.sh myapp 2 1 "v*" "dev-*,staging-*,pr-*" "latest"

# Run garbage collection at 3 AM (after retention)
0 3 * * 0 cd /path/to/registry && ./scripts/garbage-collect.sh
```

## Limitations

| Limitation | Description |
|------------|-------------|
| **One repo per run** | Run the script once per repo or wrap in a loop |
| **Name-based ordering** | "Last N" is by tag name, not push date |
| **No date-based rules** | "Delete older than 90 days" requires custom logic |
| **No repo wildcards** | Repo name cannot use `*`; tag patterns support globs (e.g. `v*`, `dev-*`) |

## Alternative: Harbor

For built-in retention policies (date-based, tag patterns, etc.), use [Harbor](https://goharbor.io/).
