#!/usr/bin/env bash
set -euo pipefail

VAULT_ADDR=${VAULT_ADDR:-"http://localhost:8200"}
VAULT_CONTAINER=${VAULT_CONTAINER:-"veni-vault"}
VAULT_TOKEN=${VAULT_TOKEN:-""}
ENV="dev"

# ─── Validate ────────────────────────────────────────────────────────────────
if [[ -z "$VAULT_TOKEN" ]]; then
  echo "❌ VAULT_TOKEN is required"
  echo "   Usage: VAULT_TOKEN=hvs.xxx bash init/vault-seed-dev.sh"
  exit 1
fi

vault() {
  docker exec \
    -e VAULT_ADDR="$VAULT_ADDR" \
    -e VAULT_TOKEN="$VAULT_TOKEN" \
    "$VAULT_CONTAINER" vault "$@"
}

echo "==> Seeding Vault secrets for env: $ENV"

# ─── Shell ────────────────────────────────────────────────────────────────────
echo "  [shell] redis"
vault kv put secret/veni/${ENV}/shell/redis \
  url="redis://:${SHELL_REDIS_PASSWORD}@10.106.5.236:6379/0"

echo "  [shell] minio"
vault kv put secret/veni/${ENV}/shell/minio \
  access_key="${SHELL_MINIO_ACCESS_KEY}" \
  secret_key="${SHELL_MINIO_SECRET_KEY}"

echo "  [shell] app"
vault kv put secret/veni/${ENV}/shell/app \
  jwt_secret="${SHELL_JWT_SECRET}" \
  keycloak_client_id="${SHELL_KC_CLIENT_ID:-shell-client}" \
  keycloak_client_secret="${SHELL_KC_CLIENT_SECRET}"

# ─── HRM ──────────────────────────────────────────────────────────────────────
echo "  [hrm] redis"
vault kv put secret/veni/${ENV}/hrm/redis \
  url="redis://:${HRM_REDIS_PASSWORD}@10.106.5.236:6379/1"

echo "  [hrm] minio"
vault kv put secret/veni/${ENV}/hrm/minio \
  access_key="${HRM_MINIO_ACCESS_KEY}" \
  secret_key="${HRM_MINIO_SECRET_KEY}"

echo "  [hrm] app"
vault kv put secret/veni/${ENV}/hrm/app \
  jwt_secret="${HRM_JWT_SECRET}" \
  keycloak_client_id="${HRM_KC_CLIENT_ID:-hrm-client}" \
  keycloak_client_secret="${HRM_KC_CLIENT_SECRET}"

# ─── Sure ─────────────────────────────────────────────────────────────────────
echo "  [sure] redis"
vault kv put secret/veni/${ENV}/sure/redis \
  url="redis://:${SURE_REDIS_PASSWORD}@10.106.5.236:6379/2"

echo "  [sure] minio"
vault kv put secret/veni/${ENV}/sure/minio \
  access_key="${SURE_MINIO_ACCESS_KEY}" \
  secret_key="${SURE_MINIO_SECRET_KEY}"

echo "  [sure] app"
vault kv put secret/veni/${ENV}/sure/app \
  jwt_secret="${SURE_JWT_SECRET}" \
  keycloak_client_id="${SURE_KC_CLIENT_ID:-sure-client}" \
  keycloak_client_secret="${SURE_KC_CLIENT_SECRET}"

# ─── Keycloak ─────────────────────────────────────────────────────────────────
echo "  [keycloak] db"
vault kv put secret/veni/${ENV}/keycloak/db \
  url="jdbc:postgresql://10.106.5.236:5432/keycloak_db" \
  username="${KC_DB_USERNAME}" \
  password="${KC_DB_PASSWORD}"

echo "  [keycloak] app"
vault kv put secret/veni/${ENV}/keycloak/app \
  hostname="${KC_HOSTNAME:-auth.dev.venizia.ai}" \
  admin_username="${KC_ADMIN_USERNAME:-admin}" \
  admin_password="${KC_ADMIN_PASSWORD}"

echo "  [keycloak] tls"
vault kv put secret/veni/${ENV}/keycloak/tls \
  cert_file="/etc/keycloak/tls/tls.crt" \
  key_file="/etc/keycloak/tls/tls.key"

echo ""
echo "============================================"
echo "  Vault secrets seeded for env: $ENV"
echo "  Verify with:"
echo "  vault kv list secret/veni/${ENV}/"
echo "============================================"
