# Venizia Infrastructure

Documentation for infrastructure components: Docker Registry, remote host setup, and operations.

## Quick Links

| Component | Description |
|-----------|-------------|
| [Docker Registry](/registry/) | Private image registry with HTTPS, auth, web UI, and S3 storage |
| [Remote Host Setup](/setup/) | Scripts to set up development environment on Ubuntu/Debian |

## Registry

- **HTTPS** via Let's Encrypt (Caddy)
- **Basic auth** with configurable credentials
- **Web UI** (Joxit or Quiq)
- **MinIO** for S3-compatible storage
- **Retention** and garbage collection scripts

[Get started with the Registry →](/registry/)

## Setup

- **zsh** + Oh My Zsh
- **Docker** + Docker Compose
- **Vim** with plugins
- **fzf** fuzzy finder

[Set up a remote host →](/setup/)
