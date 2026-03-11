---
title: Remote Host Setup
description: Automated setup script for zsh, Docker, and Vim on Ubuntu/Debian or WSL.
---

# Remote Host Setup

An automated setup script for a Linux development environment on Ubuntu, Debian, or WSL.

## What Gets Installed

| Component | Details |
|-----------|---------|
| **zsh** | Z shell with [Oh My Zsh](https://ohmyz.sh) |
| **Oh My Zsh plugins** | `git`, `zsh-autosuggestions`, `zsh-syntax-highlighting`, `docker`, `docker-compose` |
| **Vim** | Configured with `.vimrc`, [vim-plug](https://github.com/junegunn/vim-plug), and plugins |
| **Vim plugins** | fzf, NERDTree, vim-prettier, vim-airline, TypeScript/JSX support |
| **fzf** | Fuzzy finder — `Ctrl+p` in Vim, `Ctrl+r` in shell |
| **Docker** | Docker Engine + Compose plugin |

## Prerequisites

- Ubuntu or Debian-based Linux (or WSL2)
- SSH access to the remote host
- `sudo` privileges on the remote host

## Quick Start

### Option 1 — Clone and run on the remote host

```bash
ssh user@remote-host
git clone <repo-url> infra && cd infra/setup
chmod +x setup.sh
./setup.sh
```

### Option 2 — Copy and run

```bash
# From your local machine
scp -r setup user@remote-host:~/
ssh user@remote-host 'cd ~/setup && chmod +x setup.sh && ./setup.sh'
```

### Option 3 — One-liner

```bash
scp -r setup user@remote-host:~/ && \
  ssh user@remote-host 'cd ~/setup && chmod +x setup.sh && ./setup.sh'
```

## After Setup

::: warning Log out and back in
The shell change to `zsh` and Docker group membership both require a new login session to take effect.
:::

```bash
# Verify installations
docker --version
docker compose version
zsh --version
vim --version
```

**WSL without systemd:** Start Docker manually after each WSL restart:

```bash
sudo /usr/local/bin/start-docker.sh
```

## Vim Keybindings

| Key | Action |
|-----|--------|
| `jk` | Escape (insert mode) |
| `Ctrl+p` | Open fzf file finder |
| `Ctrl+n` | Toggle NERDTree |
| `F8` | Toggle Tagbar |

## Tips

- **SSH keys:** Use `ssh-copy-id user@remote-host` to avoid typing your password on every connect.
- **Docker without sudo:** After logging back in, verify with `docker ps`. If permission denied, run `newgrp docker`.
- **WSL firewall:** Ensure any host firewall allows the ports your Docker services need.
- **Non-interactive:** The script is fully unattended — suitable for use in provisioning pipelines.
