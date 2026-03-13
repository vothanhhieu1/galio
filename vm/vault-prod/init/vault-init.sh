#!/usr/bin/env bash
set -euo pipefail

# vault-prod init script
# Run on vault-prod-01 AFTER both nodes are up and healthy.
# With AWS KMS auto-unseal configured, Vault unseals automatically on restart.
# This script handles first-time initialization only.

VAULT_ADDR=${VAULT_ADDR:-"http://10.0.6.10:8200"}
export VAULT_ADDR

SECRETS_DIR="$(cd "$(dirname "$0")/../secrets" && pwd)"
mkdir -p "$SECRETS_DIR"
chmod 700 "$SECRETS_DIR"

echo "==> Waiting for Vault to be ready on node 1 (10.0.6.10)..."
until vault status -address="$VAULT_ADDR" 2>/dev/null | grep -q "Initialized"; do
  sleep 2
done

# Check if already initialized
if vault status -address="$VAULT_ADDR" 2>/dev/null | grep -q "Initialized.*true"; then
  echo "  Vault is already initialized. Skipping init step."
  echo "  NOTE: With AWS KMS auto-unseal, Vault unseals automatically."
  exit 0
fi

echo "==> Initializing Vault with AWS KMS auto-unseal..."
echo "  NOTE: With awskms seal, recovery keys replace unseal keys."
vault operator init \
  -recovery-shares=5 \
  -recovery-threshold=3 \
  -format=json > "$SECRETS_DIR/init-output.json"

chmod 600 "$SECRETS_DIR/init-output.json"
echo "  Init output saved to: $SECRETS_DIR/init-output.json"

ROOT_TOKEN=$(jq -r '.root_token' "$SECRETS_DIR/init-output.json")
export VAULT_TOKEN="$ROOT_TOKEN"

echo "==> Vault is auto-unsealed via AWS KMS. No manual unseal required."

echo "==> Enabling secrets engines..."
vault secrets enable -path=secret kv-v2     || echo "  kv-v2 already enabled"
vault secrets enable database                || echo "  database already enabled"

echo "==> Enabling auth methods..."
vault auth enable kubernetes                 || echo "  kubernetes auth already enabled"

echo "==> Writing veni-app policy..."
vault policy write veni-app - <<'POLICY'
path "secret/data/veni/*" {
  capabilities = ["read"]
}
path "database/creds/shell-*" {
  capabilities = ["read"]
}
path "database/creds/hrm-*" {
  capabilities = ["read"]
}
path "database/creds/sure-*" {
  capabilities = ["read"]
}
POLICY

echo "==> Configuring Kubernetes auth..."
vault write auth/kubernetes/config \
  kubernetes_host="https://kubernetes.default.svc:443"

vault write auth/kubernetes/role/veni-app \
  bound_service_account_names="shell-api,hrm-api,sure-api,keycloak,eso-vault-auth" \
  bound_service_account_namespaces="veni-dev,veni-uat,veni-prod,external-secrets" \
  policies="veni-app" \
  ttl=1h

echo "==> Configuring PostgreSQL dynamic credentials (prod primary: 10.0.4.10)..."
vault write database/config/veni-postgres \
  plugin_name=postgresql-database-plugin \
  allowed_roles="shell-prod,hrm-prod,sure-prod" \
  connection_url="postgresql://{{username}}:{{password}}@10.0.4.10:5432/postgres?sslmode=disable" \
  username="vault_dynamic_role" \
  password="CHANGE_ME"

echo "==> Creating production database roles..."
for svc in shell hrm sure; do
  vault write "database/roles/${svc}-prod" \
    db_name=veni-postgres \
    creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT ALL ON DATABASE ${svc}_db TO \"{{name}}\";" \
    default_ttl="1h" \
    max_ttl="24h"
  echo "  Created role: ${svc}-prod"
done

echo ""
echo "============================================"
echo "  Vault PROD initialized successfully!"
echo "  Root token saved to: $SECRETS_DIR/init-output.json"
echo ""
echo "  AWS KMS auto-unseal is active."
echo "  Vault nodes will unseal automatically on restart."
echo ""
echo "  IMPORTANT:"
echo "  1. Store recovery keys (in init-output.json) in a secure"
echo "     location (e.g., AWS Secrets Manager or encrypted offline storage)."
echo "  2. DELETE init-output.json from this server once keys are secured."
echo "  3. Verify node 2 (10.0.6.11) has joined the Raft cluster:"
echo "     vault operator raft list-peers"
echo "============================================"
