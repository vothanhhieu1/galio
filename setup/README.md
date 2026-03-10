# Remote Host Setup

This folder contains scripts and configuration to set up a development environment on a **remote** Linux host (Ubuntu/Debian or WSL).

## Prerequisites

- **Remote host**: Ubuntu or Debian-based Linux (or WSL)
- **SSH access**: You must be able to SSH into the remote host
- **Sudo access**: Required on the remote host for package installation

## Quick Start

### Option 1: Clone repo on remote host

```bash
# SSH into the remote host
ssh user@remote-host

# Clone the repo (or pull if already cloned)
git clone <repo-url> infra && cd infra/setup

chmod +x setup.sh
./setup.sh
```

### Option 2: Copy setup files to remote host

```bash
# From your local machine, copy the setup folder to the remote host
scp -r setup user@remote-host:~/

# SSH in and run
ssh user@remote-host
cd ~/setup
chmod +x setup.sh
./setup.sh
```

### Option 3: Run remotely in one command

```bash
# From your local machine (ensure setup folder is on remote first)
scp -r setup user@remote-host:~/
ssh user@remote-host 'cd ~/setup && chmod +x setup.sh && ./setup.sh'
```

## What Gets Installed

| Component | Description |
|-----------|-------------|
| **zsh** | Z shell with Oh My Zsh framework |
| **Oh My Zsh plugins** | git, zsh-autosuggestions, zsh-syntax-highlighting, docker, docker-compose |
| **vim** | Vim editor with `.vimrc` configuration |
| **vim-plug** | Plugin manager for Vim |
| **fzf** | Fuzzy finder (used by fzf.vim) |
| **Docker** | Docker Engine + Docker Compose |

## Vim Configuration

The `.vimrc` includes:

- **Plugins**: fzf, NERDTree, vim-prettier, vim-airline, TypeScript/JSX support
- **Keybindings**: `jk` → Esc, `Ctrl+p` → FZF, `Ctrl+n` → NERDTree, `F8` → Tagbar
- **Settings**: 2-space indent, line numbers, clipboard integration

## After Setup

1. **Log out and log back in** (or run `exec zsh`) so the default shell change takes effect.
2. **Verify installations**:
   ```bash
   docker --version
   vim --version
   zsh --version
   ```
3. **WSL only**: If Docker was installed without systemd, run `sudo /usr/local/bin/start-docker.sh` after each WSL restart.
4. **Docker group**: Run `newgrp docker` or log out/in to use Docker without `sudo`.

## Remote Host Tips

- **SSH keys**: Use `ssh-copy-id user@remote-host` to avoid typing passwords.
- **Firewall**: Ensure port 22 (SSH) is open. Docker may need additional ports for your services.
- **Non-interactive**: The script runs unattended; suitable for automation or CI.

## WSL Notes

- If the remote host is WSL, the script detects it and adjusts Docker installation when systemd is not available.
- In WSL without systemd, Docker daemon must be started manually after each restart.

## Files

| File | Purpose |
|------|---------|
| `setup.sh` | Main setup script |
| `.vimrc` | Vim configuration (copied to `~/.vimrc`) |
