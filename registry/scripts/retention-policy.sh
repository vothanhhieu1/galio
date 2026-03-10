#!/bin/bash
# Apply retention: keep last N tags per repo. Delete the rest, then run GC.
# Usage: ./retention-policy.sh <repo> <keep_count> [exclude_tag1,exclude_tag2]
# Example: ./retention-policy.sh myapp 10 latest,main
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGISTRY_DIR="$(dirname "$SCRIPT_DIR")"
REPO="${1:?Usage: $0 <repo> <keep_count> [exclude_tags]}"
KEEP="${2:?Usage: $0 <repo> <keep_count> [exclude_tags]}"
EXCLUDE="${3:-latest}"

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

echo "Repo: $REPO, keep: $KEEP, exclude: $EXCLUDE"

TAGS=$(curl -s -u "$USER:$PASS" "$REGISTRY_URL/v2/$REPO/tags/list?n=1000" | jq -r '.tags[]?' 2>/dev/null || true)
if [ -z "$TAGS" ]; then
    echo "No tags found or repo does not exist."
    exit 0
fi

TAG_COUNT=$(echo "$TAGS" | wc -l)
echo "Found $TAG_COUNT tags"

if [ "$TAG_COUNT" -le "$KEEP" ]; then
    echo "Keeping all tags."
    exit 0
fi

# Sort tags (newest first by name), skip excluded, delete beyond keep
kept=0
while read -r tag; do
    if echo ",$EXCLUDE," | grep -q ",$tag,"; then
        continue
    fi
    if [ "$kept" -lt "$KEEP" ]; then
        kept=$((kept + 1))
        continue
    fi
    DIGEST=$(curl -s -I -u "$USER:$PASS" \
        -H "Accept: application/vnd.docker.distribution.manifest.v2+json" \
        "$REGISTRY_URL/v2/$REPO/manifests/$tag" | grep -i "Docker-Content-Digest" | awk '{print $2}' | tr -d '\r')
    if [ -n "$DIGEST" ]; then
        echo "Deleting $REPO:$tag"
        curl -s -X DELETE -u "$USER:$PASS" "$REGISTRY_URL/v2/$REPO/manifests/$DIGEST" > /dev/null
    fi
done < <(echo "$TAGS" | sort -rV)

echo "Done. Run ./garbage-collect.sh to reclaim disk space."
