---
layout: home

hero:
  name: Venizia Infra
  text: Private Docker Registry
  tagline: Production-ready with HTTPS, S3 storage, web UI, monitoring, and CI/CD integration — self-hosted in minutes.
  actions:
    - theme: brand
      text: Get Started
      link: /registry/
    - theme: alt
      text: Production Checklist
      link: /registry/production

features:
  - icon: 🔒
    title: Secure by Default
    details: HTTPS via Let's Encrypt (Caddy), bcrypt basic auth, and required credentials — no insecure defaults.

  - icon: 📦
    title: S3-Compatible Storage
    details: Images stored in MinIO with full garbage collection, tag retention policies, and automated backups.

  - icon: 🔄
    title: CI/CD Ready
    details: Drop-in examples for GitHub Actions, GitLab CI, Jenkins, and generic Docker workflows including multi-arch builds.

  - icon: 📊
    title: Observable
    details: Prometheus metrics and Grafana dashboards via a single compose overlay. Registry and Caddy metrics included.

  - icon: ⚙️
    title: Automated Maintenance
    details: Scheduled backups, garbage collection, and tag retention run inside Docker via the cron overlay — no host cron needed.

  - icon: 🛡️
    title: Rate Limiting
    details: Optional custom Caddy build with per-IP rate limiting to protect the registry API from abuse and CI loops.
---
