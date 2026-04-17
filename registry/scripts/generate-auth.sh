#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AUTH_DIR="$(dirname "$SCRIPT_DIR")/config/auth"

mkdir -p "$AUTH_DIR"
cd "$AUTH_DIR"

if [ -f caddy-users.caddy ] && [ "$1" != "-f" ]; then
    echo "Auth already exists. Use -f to overwrite."
    exit 1
fi

echo "Create registry user (basic auth)"
read -p "Username: " USER
read -s -p "Password: " PASS
echo

# Generate bcrypt hash and create Caddy basicauth config
if command -v htpasswd &>/dev/null; then
    HASH=$(htpasswd -Bbn "$USER" "$PASS" | cut -d: -f2)
else
    HASH=$(docker run --rm --entrypoint htpasswd httpd:2 -Bbn "$USER" "$PASS" | cut -d: -f2)
fi

# Use basic_auth block format (basicauth deprecated in Caddy v2.8+)
# Quote username if it contains @ or spaces
if [[ "$USER" == *"@"* ]] || [[ "$USER" == *" "* ]]; then
    echo "basic_auth * {" > caddy-users.caddy
    echo "    \"$USER\" $HASH" >> caddy-users.caddy
else
    echo "basic_auth * {" > caddy-users.caddy
    echo "    $USER $HASH" >> caddy-users.caddy
fi
echo "}" >> caddy-users.caddy
echo "Auth file created at $AUTH_DIR/caddy-users.caddy"
echo "Restart Caddy: docker compose restart caddy"
