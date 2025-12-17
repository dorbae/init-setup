#!/usr/bin/env bash
set -euo pipefail

install_ansible() {
  # NOTE: We intentionally do NOT pin an ancient ansible version.
  # On macOS, pipx can pick up a bleeding-edge Python (e.g. 3.14) which
  # may break ansible imports. Prefer Homebrew there for stability.
  local requested_version="${1:-}"

  if [ "${FAMILY:-}" = "macos" ]; then
    log "Installing Ansible via Homebrew (macOS): stable Python/packaging"
    if has pipx && pipx list 2>/dev/null | grep -qi "^package ansible\b"; then
      warn "Removing existing pipx ansible (to avoid Python mismatch issues)."
      pipx uninstall ansible || true
    fi
    brew_install ansible
    log "Ansible=$(ansible --version 2>/dev/null | head -n 1 || true)"
    return
  fi

  log "Installing Ansible (prefer pipx)"
  if has pipx; then
    # Choose a stable Python for pipx if available.
    local pipx_py=""
    for cand in python3.12 python3.13 python3; do
      if command -v "$cand" >/dev/null 2>&1; then
        pipx_py="$(command -v "$cand")"
        break
      fi
    done

    if pipx list 2>/dev/null | grep -qi "^package ansible\b"; then
      pipx uninstall ansible || true
    fi

    if [ -n "$requested_version" ]; then
      pipx install --python "$pipx_py" "ansible==$requested_version"
    else
      pipx install --python "$pipx_py" ansible
    fi

    log "Ansible=$(ansible --version 2>/dev/null | head -n 1 || true)"
    return
  fi

  warn "pipx not available; falling back to system package manager (version may differ)."
  case "${FAMILY:-}" in
    debian) apt_install ansible ;;
    rhel) dnf_install ansible ;;
    *) die "Unsupported OS family for ansible install: ${FAMILY:-unknown}" ;;
  esac
}
