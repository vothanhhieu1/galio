#!/bin/bash
# Apply retention: keep last N tags per repo. Delete the rest, then run GC.
# Usage (simple):   ./retention-policy.sh <repo> <keep_count> [exclude_tags]
# Usage (by tag):   ./retention-policy.sh <repo> <prod_keep> <nonprod_keep> <prod_pattern> <nonprod_pattern> [exclude_tags]
# Example:          ./retention-policy.sh myapp 10 latest,main
# Example:          ./retention-policy.sh myapp 2 1 "v*" "dev-*,staging-*,pr-*" "latest"
# Dry run:          DRY_RUN=1 ./retention-policy.sh myapp 10
set -e

DRY_RUN="${DRY_RUN:-0}"
NL=$'\n'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGISTRY_DIR="$(dirname "$SCRIPT_DIR")"

# Parse args: simple mode (2-3 args) vs tag-pattern mode (5-6 args)
if [ $# -ge 5 ]; then
    REPO="${1:?}"
    PROD_KEEP="${2:?}"
    NONPROD_KEEP="${3:?}"
    PROD_PATTERN="${4:?}"
    NONPROD_PATTERN="${5:?}"
    EXCLUDE="${6:-latest}"
    TAG_PATTERN_MODE=1
else
    REPO="${1:?Usage: $0 <repo> <keep_count> [exclude_tags] or <repo> <prod_keep> <nonprod_keep> <prod_pattern> <nonprod_pattern> [exclude_tags]}"
    KEEP="${2:?Usage: $0 <repo> <keep_count> [exclude_tags]}"
    EXCLUDE="${3:-latest}"
    TAG_PATTERN_MODE=0
fi

if [ ! -f "$REGISTRY_DIR/.env" ]; then
    echo "Create .env with REGISTRY_DOMAIN, REGISTRY_USER, REGISTRY_PASS"
    exit 1
fi

source "$REGISTRY_DIR/.env"
REGISTRY_URL="https://${REGISTRY_DOMAIN:-localhost}"
USER="${REGISTRY_USER:-}"
PASS="${REGISTRY_PASS:-}"

if [ -z "$USER" ] || [ -z "$PASS" ]; then
    echo "Set REGISTRY_USER and REGISTRY_PASS in .env"
    exit 1
fi

# Check if tag matches any pattern (comma-separated globs)
matches_pattern() {
    local tag="$1"
    local patterns="$2"
    local IFS=,
    for p in $patterns; do
        p="${p#"${p%%[! ]*}"}"
        p="${p%"${p##*[! ]}"}"
        if [[ "$tag" == $p ]]; then
            return 0
        fi
    done
    return 1
}

if [ "$TAG_PATTERN_MODE" -eq 1 ]; then
    echo "Repo: $REPO, prod: keep $PROD_KEEP ($PROD_PATTERN), nonprod: keep $NONPROD_KEEP ($NONPROD_PATTERN), exclude: $EXCLUDE"
else
    echo "Repo: $REPO, keep: $KEEP, exclude: $EXCLUDE"
fi

# Fetch all tags with pagination (follow Link headers)
fetch_all_tags() {
    local url="$REGISTRY_URL/v2/$REPO/tags/list?n=1000"
    local all_tags=""
    while [ -n "$url" ]; do
        local headers body tags link
        # Write headers to a temp file, body to stdout — avoids fragile header/body splitting
        local header_file
        header_file=$(mktemp)
        body=$(curl -s -D "$header_file" -u "$USER:$PASS" "$url")
        tags=$(echo "$body" | jq -r '.tags[]?' 2>/dev/null || true)
        if [ -n "$tags" ]; then
            all_tags="${all_tags:+$all_tags$NL}$tags"
        fi
        # Parse Link header for next page
        link=$(grep -i '^Link:' "$header_file" | grep 'rel="next"' | sed 's/.*<\([^>]*\)>.*/\1/' | tr -d '\r' || true)
        rm -f "$header_file"
        url="$link"
    done
    echo "$all_tags" | grep -v '^$' || true
}

TAGS=$(fetch_all_tags)
if [ -z "$TAGS" ]; then
    echo "No tags found or repo does not exist."
    exit 0
fi

TAG_COUNT=$(echo "$TAGS" | wc -l)
echo "Found $TAG_COUNT tags"

delete_tag() {
    local tag="$1"
    local digest
    digest=$(curl -s -I -u "$USER:$PASS" \
        -H "Accept: application/vnd.docker.distribution.manifest.v2+json,application/vnd.oci.image.manifest.v1+json,application/vnd.oci.image.index.v1+json" \
        "$REGISTRY_URL/v2/$REPO/manifests/$tag" \
        | grep -i "Docker-Content-Digest\|OCI-Content-Digest" \
        | awk '{print $2}' | tr -d '\r' | head -1)
    if [ -n "$digest" ]; then
        if [ "$DRY_RUN" = "1" ]; then
            echo "[dry-run] Would delete $REPO:$tag ($digest)"
        else
            echo "Deleting $REPO:$tag"
            curl -s -X DELETE -u "$USER:$PASS" "$REGISTRY_URL/v2/$REPO/manifests/$digest" > /dev/null
        fi
    else
        echo "Warning: could not resolve digest for $REPO:$tag, skipping"
    fi
}

if [ "$TAG_PATTERN_MODE" -eq 1 ]; then
    # Tag-pattern mode: split by pattern, keep N newest per group
    prod_tags=""
    nonprod_tags=""
    while read -r tag; do
        if echo ",$EXCLUDE," | grep -q ",$tag,"; then
            continue
        fi
        if matches_pattern "$tag" "$PROD_PATTERN"; then
            prod_tags="${prod_tags:+$prod_tags$NL}$tag"
        elif matches_pattern "$tag" "$NONPROD_PATTERN"; then
            nonprod_tags="${nonprod_tags:+$nonprod_tags$NL}$tag"
        else
            nonprod_tags="${nonprod_tags:+$nonprod_tags$NL}$tag"
        fi
    done < <(echo "$TAGS")

    # Build keep sets: first N of each group (sorted newest first)
    keep_tags=""
    if [ -n "$prod_tags" ]; then
        keep_tags=$(echo "$prod_tags" | sort -rV | head -n "$PROD_KEEP")
    fi
    if [ -n "$nonprod_tags" ]; then
        keep_tags="${keep_tags:+$keep_tags$NL}$(echo "$nonprod_tags" | sort -rV | head -n "$NONPROD_KEEP")"
    fi

    # Delete tags not in keep set (never delete excluded)
    while read -r tag; do
        [ -z "$tag" ] && continue
        if echo ",$EXCLUDE," | grep -q ",$tag,"; then
            continue
        fi
        if echo "$keep_tags" | grep -qFx "$tag"; then
            continue
        fi
        delete_tag "$tag"
    done < <(echo "$TAGS")
else
    # Simple mode: single keep count for all
    if [ "$TAG_COUNT" -le "$KEEP" ]; then
        echo "Keeping all tags."
        exit 0
    fi
    kept=0
    while read -r tag; do
        if echo ",$EXCLUDE," | grep -q ",$tag,"; then
            continue
        fi
        if [ "$kept" -lt "$KEEP" ]; then
            kept=$((kept + 1))
            continue
        fi
        delete_tag "$tag"
    done < <(echo "$TAGS" | sort -rV)
fi

if [ "$DRY_RUN" = "1" ]; then
    echo "Done (dry-run). No tags were deleted."
else
    echo "Done. Run ./garbage-collect.sh to reclaim disk space."
fi
