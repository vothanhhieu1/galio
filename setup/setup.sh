#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

echo_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

echo_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Script directory (for .vimrc)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Detect if running in WSL
IS_WSL=false
HAS_SYSTEMD=false

if grep -qEi "(Microsoft|WSL)" /proc/version 2>/dev/null; then
    IS_WSL=true
    echo_info "WSL environment detected"
fi

# Check if systemd is available and actually working
if command -v systemctl &> /dev/null; then
    if [ -d /run/systemd/system ] && systemctl list-units --type=service > /dev/null 2>&1; then
        HAS_SYSTEMD=true
        echo_info "systemd is available and working"
    else
        if [ "$IS_WSL" = true ]; then
            echo_warn "systemctl found but systemd is not active (common in WSL without systemd enabled)"
        fi
    fi
fi

echo_info "Starting setup (zsh, Oh My Zsh, vim, Docker)..."

# Update package list
echo_info "Updating package list..."
sudo apt-get update

# Install zsh, vim, and dependencies for .vimrc plugins
echo_info "Installing zsh, vim, and vim plugin dependencies..."
sudo apt-get install -y \
    zsh \
    vim \
    git \
    curl \
    silversearcher-ag \
    universal-ctags \
    nodejs \
    npm

# Install Oh My Zsh
if [ ! -d "$HOME/.oh-my-zsh" ]; then
    echo_info "Installing Oh My Zsh..."

    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended

    echo_info "Oh My Zsh installed successfully"

    # Change default shell to zsh
    ZSH_PATH=$(which zsh)
    if [ -n "$ZSH_PATH" ] && [ "$SHELL" != "$ZSH_PATH" ]; then
        echo_info "Changing default shell to zsh..."
        if chsh -s "$ZSH_PATH"; then
            echo_info "Default shell changed to zsh: $ZSH_PATH"
            echo_warn "You need to log out and log back in for the shell change to take effect"
        else
            echo_warn "Failed to change default shell. You can manually change it with: chsh -s $(which zsh)"
        fi
    fi
else
    echo_info "Oh My Zsh is already installed"
fi

# Install Oh My Zsh plugins
if [ -d "$HOME/.oh-my-zsh" ]; then
    echo_info "Installing Oh My Zsh plugins..."

    ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
    PLUGINS_DIR="$ZSH_CUSTOM/plugins"
    mkdir -p "$PLUGINS_DIR"

    if [ ! -d "$PLUGINS_DIR/zsh-autosuggestions" ]; then
        git clone https://github.com/zsh-users/zsh-autosuggestions "$PLUGINS_DIR/zsh-autosuggestions" 2>/dev/null || true
    fi

    if [ ! -d "$PLUGINS_DIR/zsh-syntax-highlighting" ]; then
        git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$PLUGINS_DIR/zsh-syntax-highlighting" 2>/dev/null || true
    fi

    if [ -f "$HOME/.zshrc" ]; then
        if ! grep -q "zsh-autosuggestions" "$HOME/.zshrc"; then
            sed -i.bak 's/plugins=(git)/plugins=(git zsh-autosuggestions zsh-syntax-highlighting docker docker-compose)/' "$HOME/.zshrc" 2>/dev/null || true
            rm -f "$HOME/.zshrc.bak"
        fi
    fi
fi

# Configure vim based on .vimrc
echo_info "Configuring vim based on .vimrc..."

# Copy .vimrc from script directory
if [ -f "$SCRIPT_DIR/.vimrc" ]; then
    cp "$SCRIPT_DIR/.vimrc" "$HOME/.vimrc"
    echo_info ".vimrc copied from $SCRIPT_DIR"
else
    echo_warn ".vimrc not found in $SCRIPT_DIR, skipping vim configuration"
fi

# Install vim-plug
if [ ! -f "$HOME/.vim/autoload/plug.vim" ]; then
    echo_info "Installing vim-plug..."
    curl -fLo ~/.vim/autoload/plug.vim --create-dirs \
        https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim
else
    echo_info "vim-plug is already installed"
fi

# Install fzf (required by fzf.vim plugin)
if [ ! -d "$HOME/.fzf" ]; then
    echo_info "Installing fzf..."
    git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf
    ~/.fzf/install --all --no-bash --no-fish
else
    echo_info "fzf is already installed"
fi

# Install yarn for vim-prettier (if .vimrc has vim-prettier)
if [ -f "$HOME/.vimrc" ] && grep -q "vim-prettier" "$HOME/.vimrc"; then
    if ! command -v yarn &> /dev/null; then
        echo_info "Installing yarn for vim-prettier..."
        sudo npm install -g yarn 2>/dev/null || corepack enable 2>/dev/null || true
    fi
fi

# Install Vim plugins
if [ -f "$HOME/.vimrc" ] && [ -f "$HOME/.vim/autoload/plug.vim" ]; then
    echo_info "Removing old plugin versions (nerdcommenter, nerdtree, vim-prettier)..."
    rm -rf "$HOME/.vim/plugged/nerdcommenter" "$HOME/.vim/plugged/nerdtree" "$HOME/.vim/plugged/vim-prettier" 2>/dev/null || true
    echo_info "Installing Vim plugins... (this may take a few minutes)"
    vim -u "$HOME/.vimrc" -i NONE -c "PlugInstall" -c "qa"

    # Install vim-prettier dependencies if needed
    if [ -d "$HOME/.vim/plugged/vim-prettier" ] && [ -f "$HOME/.vim/plugged/vim-prettier/package.json" ]; then
        if command -v yarn &> /dev/null; then
            (cd "$HOME/.vim/plugged/vim-prettier" && yarn install --frozen-lockfile --production 2>/dev/null) || true
        fi
    fi
fi

# Create vim directories
mkdir -p ~/.vim/backup ~/.vim/swap ~/.vim/undo

# Install Docker
echo_info "Installing Docker..."

start_docker_wsl() {
    echo_info "Starting Docker daemon for WSL (without systemd)..."
    if pgrep -x "dockerd" > /dev/null; then
        echo_info "Docker daemon is already running"
        return 0
    fi
    sudo dockerd > /var/log/docker.log 2>&1 &
    local count=0
    while ! sudo docker info > /dev/null 2>&1; do
        sleep 1
        count=$((count + 1))
        if [ $count -ge 30 ]; then
            echo_error "Docker daemon failed to start within 30 seconds"
            return 1
        fi
    done
    echo_info "Docker daemon started successfully"
    return 0
}

if ! command -v docker &> /dev/null; then
    if [ "$IS_WSL" = true ] && [ "$HAS_SYSTEMD" = false ]; then
        echo_warn "WSL detected without systemd. Proceeding with manual Docker setup..."
        sudo apt-get remove -y docker docker-engine docker.io containerd runc 2>/dev/null || true

        sudo install -m 0755 -d /etc/apt/keyrings
        curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
        sudo chmod a+r /etc/apt/keyrings/docker.gpg

        echo \
          "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
          $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
          sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

        sudo apt-get update
        sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

        if ! getent group docker > /dev/null 2>&1; then
            sudo groupadd docker
        fi
        sudo usermod -aG docker $USER

        sudo mkdir -p /etc/docker
        if [ ! -f /etc/docker/daemon.json ]; then
            sudo tee /etc/docker/daemon.json > /dev/null <<EOF
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "3" },
  "storage-driver": "overlay2"
}
EOF
        fi

        sudo tee /usr/local/bin/start-docker.sh > /dev/null <<'DOCKERSCRIPT'
#!/bin/bash
if pgrep -x "dockerd" > /dev/null; then
    echo "Docker daemon is already running"
else
    echo "Starting Docker daemon..."
    sudo dockerd > /var/log/docker.log 2>&1 &
    count=0
    while ! docker info > /dev/null 2>&1; do
        sleep 1
        count=$((count + 1))
        if [ $count -ge 30 ]; then
            echo "Docker failed to start. Check /var/log/docker.log"
            exit 1
        fi
    done
    echo "Docker daemon started successfully"
fi
DOCKERSCRIPT
        sudo chmod +x /usr/local/bin/start-docker.sh
        start_docker_wsl

        echo_warn "Docker in WSL: Run 'sudo /usr/local/bin/start-docker.sh' after each WSL restart"
    else
        # Normal installation with systemd
        sudo apt-get remove -y docker docker-engine docker.io containerd runc 2>/dev/null || true

        sudo install -m 0755 -d /etc/apt/keyrings
        curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
        sudo chmod a+r /etc/apt/keyrings/docker.gpg

        echo \
          "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
          $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
          sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

        sudo apt-get update
        sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

        if ! getent group docker > /dev/null 2>&1; then
            sudo groupadd docker
        fi
        sudo usermod -aG docker $USER

        sudo mkdir -p /etc/docker
        if [ ! -f /etc/docker/daemon.json ]; then
            sudo tee /etc/docker/daemon.json > /dev/null <<EOF
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "3" },
  "storage-driver": "overlay2"
}
EOF
        fi

        if [ "$HAS_SYSTEMD" = true ]; then
            sudo systemctl enable docker.service 2>/dev/null || true
            sudo systemctl enable containerd.service 2>/dev/null || true
            sudo systemctl start docker.service 2>/dev/null || true
            sudo systemctl start containerd.service 2>/dev/null || true
        else
            if ! pgrep -x "dockerd" > /dev/null; then
                sudo dockerd > /var/log/docker.log 2>&1 &
                sleep 3
            fi
        fi

        if sudo docker run --rm hello-world > /dev/null 2>&1; then
            echo_info "Docker test passed"
        fi
        echo_warn "Log out and back in (or run 'newgrp docker') to use Docker without sudo"
    fi
else
    echo_info "Docker is already installed"
    if ! getent group docker > /dev/null 2>&1; then
        sudo groupadd docker
    fi
    if ! groups $USER | grep -q docker; then
        sudo usermod -aG docker $USER
        echo_warn "Log out and back in for Docker group changes to take effect"
    fi
    if [ "$IS_WSL" = true ] && [ "$HAS_SYSTEMD" = false ]; then
        if ! pgrep -x "dockerd" > /dev/null; then
            start_docker_wsl
        fi
    fi
fi

# Docker Compose standalone (optional, for compatibility)
if ! command -v docker-compose &> /dev/null; then
    echo_info "Installing Docker Compose standalone..."
    COMPOSE_VERSION=$(curl -s https://api.github.com/repos/docker/compose/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/')
    sudo curl -L "https://github.com/docker/compose/releases/download/${COMPOSE_VERSION}/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    sudo chmod +x /usr/local/bin/docker-compose
fi

# Fix ownership
echo_info "Fixing ownership..."
CURRENT_USER="${SUDO_USER:-$USER}"
for dir in .config .local .vim .fzf .oh-my-zsh; do
    [ -d "$HOME/$dir" ] && sudo chown -R "$CURRENT_USER:$CURRENT_USER" "$HOME/$dir" 2>/dev/null || true
done
[ -f "$HOME/.zshrc" ] && sudo chown "$CURRENT_USER:$CURRENT_USER" "$HOME/.zshrc" 2>/dev/null || true
[ -f "$HOME/.vimrc" ] && sudo chown "$CURRENT_USER:$CURRENT_USER" "$HOME/.vimrc" 2>/dev/null || true

echo ""
echo_info "============================================"
echo_info "Setup complete!"
echo_info "============================================"
echo ""
echo_info "Installed:"
echo_info "  ✓ zsh"
echo_info "  ✓ Oh My Zsh (with zsh-autosuggestions, zsh-syntax-highlighting, docker, docker-compose)"
echo_info "  ✓ vim (configured with .vimrc, vim-plug, fzf, plugins)"
echo_info "  ✓ Docker (Engine + Compose)"
echo ""
echo_warn "Next steps:"
echo_warn "  1. Log out and log back in (or run 'exec zsh')"
echo_warn "  2. Verify: docker --version, vim --version"
echo ""
