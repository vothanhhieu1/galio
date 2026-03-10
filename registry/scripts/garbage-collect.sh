#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGISTRY_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_DIR="$REGISTRY_DIR/config"
CONFIG_FILE="$CONFIG_DIR/registry-gc.yml"

# Load .env
if [ -f "$REGISTRY_DIR/.env" ]; then
    set -a
    source "$REGISTRY_DIR/.env"
    set +a
fi

MINIO_USER="${MINIO_ROOT_USER:?MINIO_ROOT_USER must be set in .env}"
MINIO_PASS="${MINIO_ROOT_PASSWORD:?MINIO_ROOT_PASSWORD must be set in .env}"
DRY_RUN=""
[ "${1:-}" = "--dry-run" ] && DRY_RUN="--dry-run"

cd "$REGISTRY_DIR"

# Derive Docker network name from project name (compose prefixes with project name)
PROJECT_NAME="${COMPOSE_PROJECT_NAME:-$(basename "$REGISTRY_DIR")}"
NETWORK="${PROJECT_NAME}_registry-net"

# Ensure registry is restarted and temp config is removed even on failure
cleanup() {
    echo "Restarting registry..."
    docker compose start registry
    rm -f "$CONFIG_FILE"
}
trap cleanup EXIT

# Generate config from template
mkdir -p "$CONFIG_DIR"
sed -e "s|__MINIO_ROOT_USER__|$MINIO_USER|g" \
    -e "s|__MINIO_ROOT_PASSWORD__|$MINIO_PASS|g" \
    "$CONFIG_DIR/registry-config.yml.template" > "$CONFIG_FILE"

echo "Stopping registry for garbage collection..."
docker compose stop registry

echo "Running garbage collection ${DRY_RUN:+(dry-run)}..."
docker run --rm \
    --network "$NETWORK" \
    -v "$CONFIG_FILE:/etc/distribution/config.yml:ro" \
    -e REGISTRY_STORAGE_S3_ACCESSKEY="$MINIO_USER" \
    -e REGISTRY_STORAGE_S3_SECRETKEY="$MINIO_PASS" \
    registry:3.0.0 \
    garbage-collect $DRY_RUN --delete-untagged /etc/distribution/config.yml

echo "Garbage collection complete."
