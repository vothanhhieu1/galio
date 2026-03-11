#!/bin/bash
# This script has been replaced by setup-local-ca.sh.
#
# Caddy manages TLS automatically:
#   - Production: Let's Encrypt (set REGISTRY_DOMAIN in .env)
#   - Localhost:  Caddy internal CA (trusted via setup-local-ca.sh)
#
# To trust the Caddy internal CA for local development:
#   ./scripts/setup-local-ca.sh
echo "This script is deprecated. Use ./scripts/setup-local-ca.sh instead."
echo "Caddy handles TLS automatically (Let's Encrypt or internal CA for localhost)."
exit 0
