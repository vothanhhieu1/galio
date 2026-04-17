-- =============================================================
-- VENI-AI non-prod database initialisation
-- Runs once on PostgreSQL primary (nonprod-storage-01)
-- =============================================================

-- shell service
CREATE DATABASE shell_db;
CREATE USER shell WITH ENCRYPTED PASSWORD 'v3n1zia25';
GRANT ALL PRIVILEGES ON DATABASE shell_db TO shell;

-- hrm service
CREATE DATABASE hrm_db;
CREATE USER hrm WITH ENCRYPTED PASSWORD 'v3n1zia25';
GRANT ALL PRIVILEGES ON DATABASE hrm_db TO hrm;

-- sure service
CREATE DATABASE sure_db;
CREATE USER sure WITH ENCRYPTED PASSWORD 'v3n1zia25';
GRANT ALL PRIVILEGES ON DATABASE sure_db TO sure;

-- keycloak
CREATE DATABASE keycloak_db;
CREATE USER keycloak WITH ENCRYPTED PASSWORD 'v3n1zia25';
GRANT ALL PRIVILEGES ON DATABASE keycloak_db TO keycloak;

-- enable pgvector extension in each database
\c shell_db
CREATE EXTENSION IF NOT EXISTS vector;

\c hrm_db
CREATE EXTENSION IF NOT EXISTS vector;

\c sure_db
CREATE EXTENSION IF NOT EXISTS vector;

-- vault dynamic credentials role
-- vault_dynamic_role must be able to create sub-roles for dynamic creds
CREATE ROLE vault_dynamic_role CREATEROLE;
GRANT vault_dynamic_role TO veni;

-- grant schema usage so dynamic roles can access tables
\c shell_db
GRANT USAGE ON SCHEMA public TO vault_dynamic_role;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO vault_dynamic_role;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO vault_dynamic_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO vault_dynamic_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO vault_dynamic_role;

\c hrm_db
GRANT USAGE ON SCHEMA public TO vault_dynamic_role;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO vault_dynamic_role;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO vault_dynamic_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO vault_dynamic_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO vault_dynamic_role;

\c sure_db
GRANT USAGE ON SCHEMA public TO vault_dynamic_role;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO vault_dynamic_role;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO vault_dynamic_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO vault_dynamic_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO vault_dynamic_role;
