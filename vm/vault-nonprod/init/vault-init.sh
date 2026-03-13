#!/usr/bin/env bash
set -euo pipefail

VAULT_ADDR=${VAULT_ADDR:-"http://10.106.5.236:8200"}
export VAULT_ADDR

SECRETS_DIR="$(cd "$(dirname "$0")/../secrets" && pwd)"
mkdir -p "$SECRETS_DIR"

echo "==> Waiting for Vault to be ready..."
until vault status -address="$VAULT_ADDR" 2>/dev/null | grep -q "Initialized"; do
  sleep 2
done

# Check if already initialized
if vault status -address="$VAULT_ADDR" 2>/dev/null | grep -q "Initialized.*true"; then
  echo "  Vault is already initialized. Skipping init step."
else
  echo "==> Initializing Vault..."
  vault operator init \
    -key-shares=5 \
    -key-threshold=3 \
    -format=json > "$SECRETS_DIR/init-output.json"

  chmod 600 "$SECRETS_DIR/init-output.json"
  echo "  Init output saved to: $SECRETS_DIR/init-output.json"
fi

ROOT_TOKEN=$(jq -r '.root_token' "$SECRETS_DIR/init-output.json")

echo "==> Unsealing Vault (3 of 5 keys)..."
for i in 0 1 2; do
  KEY=$(jq -r ".unseal_keys_b64[$i]" "$SECRETS_DIR/init-output.json")
  vault operator unseal "$KEY"
done

export VAULT_TOKEN="$ROOT_TOKEN"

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

echo "==> Configuring PostgreSQL dynamic credentials..."
vault write database/config/veni-postgres \
  plugin_name=postgresql-database-plugin \
  allowed_roles="shell-dev,shell-uat,hrm-dev,hrm-uat,sure-dev,sure-uat" \
  connection_url="postgresql://{{username}}:{{password}}@10.106.5.236:5432/postgres?sslmode=disable" \
  username="vault_dynamic_role" \
  password="CHANGE_ME"

echo "==> Creating database roles..."
for svc in shell hrm sure; do
  for env in dev uat; do
    vault write "database/roles/${svc}-${env}" \
      db_name=veni-postgres \
      creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT ALL ON DATABASE ${svc}_db TO \"{{name}}\";" \
      default_ttl="1h" \
      max_ttl="24h"
    echo "  Created role: ${svc}-${env}"
  done
done

echo ""
echo "============================================"
echo "  Vault initialized successfully!"
echo "  Root token saved to: $SECRETS_DIR/init-output.json"
echo ""
echo "  IMPORTANT: Store unseal keys securely and"
echo "  DELETE init-output.json from this server!"
echo "============================================"
