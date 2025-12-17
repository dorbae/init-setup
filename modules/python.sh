#!/usr/bin/env bash
set -euo pipefail

ensure_python_aliases() {
  # python -> python3, pip -> pip3
  if ! has python && has python3; then
    sudo ln -sf "$(command -v python3)" /usr/local/bin/python 2>/dev/null || true
  fi
  if ! has pip && has pip3; then
    sudo ln -sf "$(command -v pip3)" /usr/local/bin/pip 2>/dev/null || true
  fi
}

install_python_and_tools() {
  log "Installing Python3 + pip3 + pipx..."
  case "$FAMILY" in
    macos)
      brew_install python pipx
      ;;
    debian)
      apt_install python3 python3-pip python3-venv pipx
      ;;
    rhel)
      dnf_install python3 python3-pip python3-virtualenv
      if ! has pipx; then
        log "Installing pipx via pip3 --user..."
        python3 -m pip install --user -U pipx
        python3 -m pipx ensurepath || true
      fi
      ;;
  esac

  ensure_shell_init
  ensure_python_aliases

  log "Python=$(python --version 2>/dev/null || true) | Pip=$(pip --version 2>/dev/null || true)"
}
