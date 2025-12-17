#!/usr/bin/env bash
set -euo pipefail

gvm_source_safe() {
  # gvm's scripts intentionally run commands that may return non-zero
  # (e.g. `unalias ls` when no alias exists). Under our strict ERR trap,
  # that would abort the bootstrap. Source gvm in a relaxed context.
  local old_opts old_err_trap
  old_opts="$(set +o)"
  old_err_trap="$(trap -p ERR || true)"

  set +e
  set +u
  set +o pipefail
  trap - ERR

  export GVM_DEBUG="${GVM_DEBUG-}"

  # shellcheck disable=SC1090
  source "$HOME/.gvm/scripts/gvm"

  eval "$old_opts"
  [[ -n "$old_err_trap" ]] && eval "$old_err_trap"
}

gvm_safe() {
  # Run gvm commands with strict-mode relaxed for compatibility.
  local old_opts old_err_trap out rc
  old_opts="$(set +o)"
  old_err_trap="$(trap -p ERR || true)"

  set +e
  set +u
  set +o pipefail
  trap - ERR

  export GVM_DEBUG="${GVM_DEBUG-}"
  # shellcheck disable=SC1090
  source "$HOME/.gvm/scripts/gvm"

  out="$(gvm "$@" 2>&1)"
  rc=$?

  eval "$old_opts"
  [[ -n "$old_err_trap" ]] && eval "$old_err_trap"

  if (( rc != 0 )); then
    echo "[GVM] gvm $* failed (exit=$rc)" >&2
    echo "$out" | tail -n 80 >&2
  fi
  return $rc
}

go_latest_version() {
  # go.dev 공식 JSON에서 stable 중 최신 하나
  curl -fsSL "https://go.dev/dl/?mode=json" \
    | jq -r '[.[] | select(.stable==true)][0].version'
}

install_go_latest() {
  if [[ -d "$HOME/.gvm" ]]; then
    log "gvm already installed."
  else
    log "Installing gvm..."
    bash -c "curl -fsSL https://raw.githubusercontent.com/moovweb/gvm/master/binscripts/gvm-installer | bash"
  fi

  ensure_shell_init

  if [[ -s "$HOME/.gvm/scripts/gvm" ]]; then
    gvm_source_safe
  fi

  if ! has gvm; then
    die "gvm not available after install. Run: source ~/.gvm/scripts/gvm (or restart your terminal)"
  fi

  ensure_gvm_bootstrap_go() {
    local bootstrap="go1.4.3"
    local installed_with_brew="false"

    # If a system Go already exists (e.g. from Homebrew), use it as bootstrap.
    if command -v go >/dev/null 2>&1; then
      export GOROOT_BOOTSTRAP="$(go env GOROOT)"
      log "Using existing Go as bootstrap: $(go version)"
      log "GOROOT_BOOTSTRAP set to: $GOROOT_BOOTSTRAP"
      return 0
    fi

    # Install bootstrap compiler if missing
    if ! gvm_safe list | grep -Fq "$bootstrap"; then
      log "Installing bootstrap Go ($bootstrap) for gvm builds..."
      # Prefer binary install when available, fallback to source.
      # Note: Go 1.4.x binaries may no longer be available from gvm's sources.
      if ! gvm_safe install "$bootstrap" -B; then
        log "[WARN] gvm binary install for $bootstrap failed. Trying source compile..."
        if ! gvm_safe install "$bootstrap"; then
          log "[WARN] gvm failed to install $bootstrap. Falling back to Homebrew Go as bootstrap..."
          if has brew; then
            brew install go >/dev/null 2>&1 || brew upgrade go >/dev/null 2>&1 || true
            installed_with_brew="true"
          fi
          if ! command -v go >/dev/null 2>&1; then
            die "Failed to install bootstrap Go. Install Go via Homebrew ('brew install go') or ensure gvm can fetch $bootstrap."
          fi
        fi
      fi
    fi

    # If we installed via gvm, activate bootstrap Go so `go` exists.
    if [[ "$installed_with_brew" != "true" ]]; then
      gvm_safe use "$bootstrap" || die "Failed to activate bootstrap Go $bootstrap via gvm"
    fi

    if ! command -v go >/dev/null 2>&1; then
      die "Bootstrap Go is required to build Go via gvm, but 'go' is not in PATH. Try: source ~/.gvm/scripts/gvm"
    fi

    # gvm respects this during compilation of newer versions.
    export GOROOT_BOOTSTRAP="$(go env GOROOT)"
    log "GOROOT_BOOTSTRAP set to: $GOROOT_BOOTSTRAP"
  }

  # Ensure we can compile Go versions via gvm without failing with `go: command not found`.
  ensure_gvm_bootstrap_go

  local ver
  ver="$(go_latest_version)"
  if [[ -z "$ver" || "$ver" == "null" ]]; then
    die "Failed to detect latest Go version from go.dev"
  fi

  log "Latest Go detected: $ver"

  if gvm_safe list | grep -Fq "$ver"; then
    log "Go $ver already installed."
  else
    log "Installing Go $ver via gvm..."
    # Prefer binary if gvm has it, fallback to source compile.
    gvm_safe install "$ver" -B || gvm_safe install "$ver" || die "Failed to install Go $ver via gvm"
  fi

  gvm_safe use "$ver" --default || die "Failed to set Go $ver as default via gvm"
  log "Go=$(go version)"
}
