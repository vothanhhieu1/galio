#!/usr/bin/env bash
set -e

# Create replication user
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" <<-EOSQL
  CREATE USER replicator WITH REPLICATION ENCRYPTED PASSWORD '${POSTGRES_REPLICATION_PASSWORD}';
EOSQL

# Allow replication connections from replica
echo "host replication replicator 10.106.5.96/32 md5" >> "$PGDATA/pg_hba.conf"

# Allow k8s pods and nodes to connect to all databases
echo "host all all 10.100.0.0/16 md5" >> "$PGDATA/pg_hba.conf"
echo "host all all 10.164.0.0/24 md5" >> "$PGDATA/pg_hba.conf"

# Reload pg_hba.conf
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" -c "SELECT pg_reload_conf();"

echo "Replication user and pg_hba entry created."
