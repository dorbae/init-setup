#!/usr/bin/env bash
set -euo pipefail

install_node_lts() {
  if [[ -d "$HOME/.nvm" ]]; then
    log "nvm already installed."
  else
    log "Installing nvm..."
    curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
  fi

  ensure_shell_init

  # shellcheck disable=SC1090
  export NVM_DIR="$HOME/.nvm"
  [[ -s "$NVM_DIR/nvm.sh" ]] && . "$NVM_DIR/nvm.sh"

  if has nvm; then
    log "Installing Node LTS..."
    nvm install --lts
    nvm use --lts
    nvm alias default 'lts/*' || true
    log "Node=$(node -v) npm=$(npm -v)"
  else
    warn "nvm not on PATH yet. 새 쉘 열고 다시 실행해도 돼요."
  fi
}
