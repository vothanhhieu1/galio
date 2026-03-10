#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CERTS_DIR="$(dirname "$SCRIPT_DIR")/certs"
HOSTNAME="${1:-localhost}"

mkdir -p "$CERTS_DIR"
cd "$CERTS_DIR"

echo "Generating self-signed certificate for $HOSTNAME..."
openssl req -x509 -newkey rsa:4096 -nodes \
    -keyout key.pem \
    -out cert.pem \
    -days 365 \
    -subj "/CN=$HOSTNAME" \
    -addext "subjectAltName=DNS:$HOSTNAME,DNS:localhost,IP:127.0.0.1"

echo "Certificates created in $CERTS_DIR"
echo "  cert.pem"
echo "  key.pem"
