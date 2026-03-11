REGISTRY_DIR := registry

.PHONY: help up down logs restart status auth gc gc-dry retention backup \
        local-ca no-ui monitoring-up monitoring-down cron-up cron-down \
        minio-console-up docs-dev docs-build install-skills

help: ## Show available commands
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-22s\033[0m %s\n", $$1, $$2}'

# ── Registry ────────────────────────────────────────────────────────────────

up: ## Start all registry services
	cd $(REGISTRY_DIR) && docker compose up -d

down: ## Stop all registry services
	cd $(REGISTRY_DIR) && docker compose down

logs: ## Follow service logs
	cd $(REGISTRY_DIR) && docker compose logs -f

restart: ## Restart all services
	cd $(REGISTRY_DIR) && docker compose restart

status: ## Show service health
	cd $(REGISTRY_DIR) && docker compose ps

# ── Operations ──────────────────────────────────────────────────────────────

auth: ## Generate basic auth credentials
	cd $(REGISTRY_DIR) && bash scripts/generate-auth.sh

gc: ## Run garbage collection (stops registry briefly)
	cd $(REGISTRY_DIR) && bash scripts/garbage-collect.sh

gc-dry: ## Preview garbage collection without deleting
	cd $(REGISTRY_DIR) && bash scripts/garbage-collect.sh --dry-run

retention: ## Apply retention policy  usage: make retention REPO=myapp KEEP=10 [EXCLUDE=latest]
	cd $(REGISTRY_DIR) && bash scripts/retention-policy.sh $(REPO) $(KEEP) $(EXCLUDE)

backup: ## Backup minio_data and caddy_data volumes
	cd $(REGISTRY_DIR) && bash scripts/backup.sh

local-ca: ## Install Caddy internal CA for localhost dev (trust localhost registry)
	cd $(REGISTRY_DIR) && bash scripts/setup-local-ca.sh

# ── Overlays ─────────────────────────────────────────────────────────────────

no-ui: ## Start without web UI (Caddy proxies directly to registry)
	cd $(REGISTRY_DIR) && docker compose -f docker-compose.yml -f docker-compose.ui.none.yml up -d

monitoring-up: ## Start Prometheus + Grafana monitoring stack
	cd $(REGISTRY_DIR) && docker compose -f docker-compose.yml -f docker-compose.monitoring.yml up -d

monitoring-down: ## Stop monitoring stack
	cd $(REGISTRY_DIR) && docker compose -f docker-compose.yml -f docker-compose.monitoring.yml stop prometheus grafana

cron-up: ## Start scheduled GC + retention cron container
	cd $(REGISTRY_DIR) && docker compose -f docker-compose.yml -f docker-compose.cron.yml up -d

cron-down: ## Stop cron container
	cd $(REGISTRY_DIR) && docker compose -f docker-compose.yml -f docker-compose.cron.yml stop registry-cron

minio-console-up: ## Start MinIO web console (at MINIO_CONSOLE_DOMAIN)
	cd $(REGISTRY_DIR) && docker compose -f docker-compose.yml -f docker-compose.minio-console.yml up -d

# ── Docs ─────────────────────────────────────────────────────────────────────

docs-dev: ## Start VitePress dev server
	npm run docs:dev

docs-build: ## Build VitePress docs
	npm run docs:build

# ── Skills ────────────────────────────────────────────────────────────────────

install-skills: ## Install Claude Code skills to ~/.claude/skills/  usage: make install-skills [SKILL=name] [FORCE=1]
	@bash scripts/install-skills.sh $(if $(FORCE),--force) $(SKILL)
