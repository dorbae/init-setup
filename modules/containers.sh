#!/usr/bin/env bash
set -euo pipefail

install_container_runtime() {
  if [[ "$FAMILY" == "macos" ]]; then
    log "Installing Colima + Docker CLI (macOS)..."
    brew_install colima docker docker-compose

    log "Starting colima..."
    colima start --cpu 4 --memory 6 --disk 60 || true
    docker version || true
    return
  fi

  if has docker; then
    log "docker already installed."
    return
  fi

  log "Installing docker-ce (Linux)..."

  case "$FAMILY" in
    debian)
      sudo apt-get update -y
      sudo apt-get install -y ca-certificates curl gnupg
      sudo install -m 0755 -d /etc/apt/keyrings
      curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
      sudo chmod a+r /etc/apt/keyrings/docker.gpg
      echo \
        "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
        $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
        sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
      sudo apt-get update -y
      sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
      sudo systemctl enable --now docker || true
      ;;
    rhel)
      dnf_install dnf-plugins-core
      sudo dnf config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo
      dnf_install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
      sudo systemctl enable --now docker
      ;;
    *)
      die "Unknown Linux family: $FAMILY"
      ;;
  esac

  log "Docker installed: $(docker --version)"

  if getent group docker >/dev/null 2>&1; then
    sudo usermod -aG docker "$USER" || true
    warn "Added $USER to docker group. 로그아웃/로그인 후 적용될 수 있어요."
  fi
}
