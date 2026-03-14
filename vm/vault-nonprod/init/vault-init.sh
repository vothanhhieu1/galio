#!/usr/bin/env bash
set -euo pipefail

VAULT_ADDR=${VAULT_ADDR:-"http://localhost:8200"}
VAULT_CONTAINER=${VAULT_CONTAINER:-"veni-vault"}
export VAULT_ADDR

# Run vault CLI inside the Docker container, forwarding auth env vars
vault() {
  docker exec \
    -e VAULT_ADDR="$VAULT_ADDR" \
    -e VAULT_TOKEN="${VAULT_TOKEN:-}" \
    "$VAULT_CONTAINER" vault "$@"
}

# Resolve secrets dir without requiring it to exist first
SECRETS_DIR="$(dirname "$0")/../secrets"
SECRETS_DIR="$(cd "$(dirname "$SECRETS_DIR")" && pwd)/$(basename "$SECRETS_DIR")"
mkdir -p "$SECRETS_DIR"

# Validate required env vars before doing anything
if [[ -z "${VAULT_DB_PASSWORD:-}" ]]; then
  echo "❌ VAULT_DB_PASSWORD is required (password for vault_dynamic_role in Postgres)"
  echo "   Usage: VAULT_DB_PASSWORD=<password> bash init/vault-init.sh"
  exit 1
fi

if [[ -z "${K8S_HOST:-}" ]]; then
  echo "❌ K8S_HOST is required (Kubernetes API server URL)"
  echo "   Usage: K8S_HOST=https://<api-server>:6443 bash init/vault-init.sh"
  exit 1
fi

echo "==> Waiting for Vault to be ready..."
until curl -sf "${VAULT_ADDR}/v1/sys/health" -o /dev/null --max-time 2; do
  echo "  Vault not ready, retrying..."
  sleep 2
done
echo "  Vault is up."

# Initialize if not already done
VAULT_INITIALIZED=$(curl -s "${VAULT_ADDR}/v1/sys/health" | grep -o '"initialized":[a-z]*' | cut -d: -f2)
if [[ "$VAULT_INITIALIZED" == "true" ]]; then
  echo "  Vault is already initialized. Skipping init step."
  if [[ ! -f "$SECRETS_DIR/init-output.json" ]]; then
    echo "❌ Vault already initialized but $SECRETS_DIR/init-output.json not found."
    echo "   Provide it manually to continue."
    exit 1
  fi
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
  if [[ -z "$KEY" || "$KEY" == "null" ]]; then
    echo "❌ Failed to read unseal key [$i] from $SECRETS_DIR/init-output.json"
    exit 1
  fi
  docker exec \
    -e VAULT_ADDR="$VAULT_ADDR" \
    "$VAULT_CONTAINER" vault operator unseal "$KEY"
done

export VAULT_TOKEN="$ROOT_TOKEN"

echo "==> Enabling secrets engines..."
vault secrets enable -path=secret kv-v2  || echo "  kv-v2 already enabled"
vault secrets enable database             || echo "  database already enabled"

echo "==> Enabling auth methods..."
vault auth enable kubernetes              || echo "  kubernetes auth already enabled"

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
  kubernetes_host="$K8S_HOST"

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
  password="$VAULT_DB_PASSWORD"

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
