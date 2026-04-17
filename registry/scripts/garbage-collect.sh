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
IS_DRY_RUN=false
[ "${1:-}" = "--dry-run" ] && IS_DRY_RUN=true

cd "$REGISTRY_DIR"

# Derive Docker network name from project name (compose prefixes with project name)
PROJECT_NAME="${COMPOSE_PROJECT_NAME:-$(basename "$REGISTRY_DIR")}"
NETWORK="${PROJECT_NAME}_registry-net"

# Generate config from template (always needed; cleaned up on exit)
mkdir -p "$CONFIG_DIR"
sed -e "s|__MINIO_ROOT_USER__|$MINIO_USER|g" \
    -e "s|__MINIO_ROOT_PASSWORD__|$MINIO_PASS|g" \
    "$CONFIG_DIR/registry-config.yml.template" > "$CONFIG_FILE"

if [ "$IS_DRY_RUN" = true ]; then
    # Dry-run: registry stays running, GC only marks — no data is deleted
    echo "Running garbage collection (dry-run, registry stays up)..."
    docker run --rm \
        --network "$NETWORK" \
        -v "$CONFIG_FILE:/etc/distribution/config.yml:ro" \
        -e REGISTRY_STORAGE_S3_ACCESSKEY="$MINIO_USER" \
        -e REGISTRY_STORAGE_S3_SECRETKEY="$MINIO_PASS" \
        registry:3.0.0 \
        garbage-collect --dry-run --delete-untagged /etc/distribution/config.yml
    rm -f "$CONFIG_FILE"
    echo "Dry-run complete. No data was deleted."
else
    # Real run: registry must be stopped to avoid corruption
    cleanup() {
        echo "Restarting registry..."
        docker compose start registry
        rm -f "$CONFIG_FILE"
    }
    trap cleanup EXIT

    echo "Stopping registry for garbage collection..."
    docker compose stop registry

    echo "Running garbage collection..."
    docker run --rm \
        --network "$NETWORK" \
        -v "$CONFIG_FILE:/etc/distribution/config.yml:ro" \
        -e REGISTRY_STORAGE_S3_ACCESSKEY="$MINIO_USER" \
        -e REGISTRY_STORAGE_S3_SECRETKEY="$MINIO_PASS" \
        registry:3.0.0 \
        garbage-collect --delete-untagged /etc/distribution/config.yml

    echo "Garbage collection complete."
fi
