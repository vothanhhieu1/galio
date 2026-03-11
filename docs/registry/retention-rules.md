---
title: Retention Rules
description: Configure tag retention to keep your registry lean using retention-policy.sh.
---

# Retention Rules

`retention-policy.sh` enforces tag limits per repository. It deletes tags via the Registry API, then [garbage collection](/registry/garbage-collection) reclaims the freed storage.

::: info Run GC after retention
Retention only deletes tag references. Run `make gc` after retention to free actual disk space.
:::

## Modes

### Simple mode — keep last N tags

```bash
./scripts/retention-policy.sh <repo> <keep_count> [exclude_tags]
```

### Pattern mode — separate limits for prod and non-prod

```bash
./scripts/retention-policy.sh <repo> <prod_keep> <nonprod_keep> <prod_pattern> <nonprod_pattern> [exclude_tags]
```

| Argument | Required | Description |
|----------|:--------:|-------------|
| `repo` | ✅ | Repository name (e.g. `myapp`) |
| `keep_count` / `prod_keep` | ✅ | Tags to keep (simple: all; pattern: production group) |
| `nonprod_keep` | Pattern only | Tags to keep for non-production |
| `prod_pattern` | Pattern only | Glob(s) matching production tags — e.g. `v*`, `release-*` |
| `nonprod_pattern` | Pattern only | Glob(s) matching non-production tags — e.g. `dev-*,pr-*` |
| `exclude_tags` | ❌ | Comma-separated tags to never delete (default: `latest`) |

## Examples

**Keep last 10 tags, protect `latest` and `main`:**

```bash
./scripts/retention-policy.sh myapp 10 "latest,main"
```

**Production (keep 2) vs non-production (keep 1) by tag pattern:**

```bash
./scripts/retention-policy.sh myapp 2 1 "v*" "dev-*,staging-*,pr-*" "latest"
```

This keeps `v1.2.3` + `v1.2.2` (current + previous), one `dev-*` tag, and never deletes `latest`.

**Apply to multiple repos:**

```bash
for repo in myapp frontend backend; do
  ./scripts/retention-policy.sh "$repo" 5 "latest"
done
./scripts/garbage-collect.sh
```

**Dry-run (preview without deleting):**

```bash
DRY_RUN=1 ./scripts/retention-policy.sh myapp 10
```

## How Tags Are Ordered

Tags are sorted by **name** using version-aware sort (`sort -rV`). This means `v1.10.0 > v1.9.0 > v1.2.0`, which is correct for semantic versions.

::: warning Non-semver tag names
For tags like `build-1234` or dates (`20260101`), name-based sort may not match push order. Use consistent naming conventions to ensure predictable results.
:::

## Prerequisites

Add to `.env`:

```bash
REGISTRY_DOMAIN=registry.example.com
REGISTRY_USER=your-username
REGISTRY_PASS=your-password
```

`jq` must be installed on the machine running the script.

## Automated Schedule

Edit `config/crontab` to add your repos, then start the cron overlay:

```bash
# config/crontab — add one line per repo
0 2 * * 0 cd /registry && bash scripts/retention-policy.sh myapp 2 1 "v*" "dev-*,pr-*" latest >> /proc/1/fd/1 2>&1

# Then run GC
make cron-up
```

## Limitations

| Limitation | Notes |
|------------|-------|
| One repo per invocation | Wrap in a shell loop for multiple repos |
| Name-based ordering | Not push-date order — use consistent tag naming |
| No date-based rules | "Delete older than 90 days" requires custom logic |
| No repo wildcards | Tag patterns support globs; repo name must be exact |
