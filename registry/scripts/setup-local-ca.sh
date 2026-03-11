#!/bin/bash
# Install Caddy's internal CA certificate for local development.
# Allows Docker and browsers to trust a localhost registry without insecure-registries.
# Usage: ./scripts/setup-local-ca.sh [caddy-container-name]
set -e

CADDY_CONTAINER="${1:-registry-caddy}"
CERT_DIR_SYSTEM="/usr/local/share/ca-certificates"
CERT_FILE="caddy-local-root.crt"
TMP_CERT="/tmp/$CERT_FILE"

echo "Extracting Caddy internal CA from container '$CADDY_CONTAINER'..."
if ! docker inspect "$CADDY_CONTAINER" > /dev/null 2>&1; then
    echo "Error: container '$CADDY_CONTAINER' is not running."
    echo "Start the registry first: docker compose up -d"
    exit 1
fi

docker exec "$CADDY_CONTAINER" cat /data/caddy/pki/authorities/local/root.crt > "$TMP_CERT"

if [ ! -s "$TMP_CERT" ]; then
    echo "Error: CA cert is empty. Has Caddy received its first HTTPS request yet?"
    echo "Try: curl -k https://localhost"
    exit 1
fi

echo "Installing to system trust store (requires sudo)..."
sudo cp "$TMP_CERT" "$CERT_DIR_SYSTEM/$CERT_FILE"
sudo update-ca-certificates

# Trust in Docker daemon (for docker push/pull to localhost)
DOCKER_CERT_DIR="/etc/docker/certs.d/localhost"
echo "Installing to Docker trust store: $DOCKER_CERT_DIR"
sudo mkdir -p "$DOCKER_CERT_DIR"
sudo cp "$TMP_CERT" "$DOCKER_CERT_DIR/ca.crt"

rm -f "$TMP_CERT"

echo ""
echo "Done. Restart the Docker daemon for the change to take effect:"
if command -v systemctl &>/dev/null && systemctl is-active docker &>/dev/null; then
    echo "  sudo systemctl restart docker"
else
    echo "  sudo /usr/local/bin/start-docker.sh   # WSL without systemd"
fi
