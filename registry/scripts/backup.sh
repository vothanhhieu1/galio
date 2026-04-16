#!/bin/bash
# Backup registry volumes (minio_data and caddy_data) to dated tar archives.
# Usage: ./scripts/backup.sh [backup-dir]
# Env:   BACKUP_DIR override, COMPOSE_PROJECT_NAME for volume prefix
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGISTRY_DIR="$(dirname "$SCRIPT_DIR")"

BACKUP_DIR="${1:-${BACKUP_DIR:-$REGISTRY_DIR/backups}}"
DATE=$(date +%Y%m%d-%H%M%S)
PROJECT="${COMPOSE_PROJECT_NAME:-$(basename "$REGISTRY_DIR")}"

mkdir -p "$BACKUP_DIR"

backup_volume() {
    local volume="$1"
    local name="$2"
    local archive="$BACKUP_DIR/${name}-${DATE}.tar.gz"
    echo "Backing up ${volume} → $(basename "$archive")..."
    docker run --rm \
        -v "${volume}:/data:ro" \
        -v "$BACKUP_DIR:/backup" \
        alpine tar czf "/backup/${name}-${DATE}.tar.gz" -C /data .
    echo "  $(du -h "$archive" | cut -f1)  $archive"
}

backup_volume "${PROJECT}_minio_data" "minio"
backup_volume "${PROJECT}_caddy_data" "caddy"

# Prune archives older than BACKUP_RETAIN_DAYS (default: 7)
RETAIN="${BACKUP_RETAIN_DAYS:-7}"
pruned=$(find "$BACKUP_DIR" -name "*.tar.gz" -mtime +"$RETAIN" -print -delete 2>/dev/null | wc -l)
[ "$pruned" -gt 0 ] && echo "Pruned $pruned archive(s) older than ${RETAIN} days."

echo "Backup complete → $BACKUP_DIR"
