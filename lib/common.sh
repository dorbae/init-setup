#!/usr/bin/env bash
set -euo pipefail

log()  { printf "\n\033[1;34m[INFO]\033[0m %s\n" "$*"; }
warn() { printf "\n\033[1;33m[WARN]\033[0m %s\n" "$*"; }
die()  { printf "\n\033[1;31m[ERR ]\033[0m %s\n" "$*"; exit 1; }

# Print a clear, actionable error when any command fails (fail-fast).
# Enable it from the entrypoint (bootstrap.sh) with: enable_error_trap
enable_error_trap() {
  # Avoid double-trapping if someone calls it twice.
  trap - ERR 2>/dev/null || true

  _bootstrap_on_error() {
    local exit_code=$?
    # Best-effort context (works in bash; harmless elsewhere)
    local cmd="${BASH_COMMAND-}" 
    local src="${BASH_SOURCE[1]-${BASH_SOURCE[0]-}}"
    local line="${BASH_LINENO[0]-${LINENO-}}"

    printf "\n\033[1;31m[ERR ]\033[0m Command failed (exit=%s)\n" "$exit_code" 1>&2
    [[ -n "$src" ]]  && printf "      file: %s\n" "$src" 1>&2
    [[ -n "$line" ]] && printf "      line: %s\n" "$line" 1>&2
    [[ -n "$cmd" ]]  && printf "       cmd: %s\n" "$cmd" 1>&2
    printf "\nTip: rerun with DRY_RUN=true or comment out modules to isolate.\n\n" 1>&2
    exit "$exit_code"
  }

  # -E makes ERR trap inherited by functions/subshells (bootstrap.sh enables -E)
  trap _bootstrap_on_error ERR
}

has() { command -v "$1" >/dev/null 2>&1; }

append_if_missing() {
  local file="$1"
  local line="$2"
  mkdir -p "$(dirname "$file")" 2>/dev/null || true
  touch "$file"
  if ! grep -Fqs "$line" "$file"; then
    printf "\n%s\n" "$line" >> "$file"
  fi
}

ensure_shell_init() {
  local zshrc="$HOME/.zshrc"
  local bashrc="$HOME/.bashrc"

  # NVM
  append_if_missing "$zshrc" 'export NVM_DIR="$HOME/.nvm"'
  append_if_missing "$zshrc" '[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"'
  append_if_missing "$bashrc" 'export NVM_DIR="$HOME/.nvm"'
  append_if_missing "$bashrc" '[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"'

  # GVM (safe even if user has `set -u` in their shell)
  append_if_missing "$zshrc" 'if [[ -s "$HOME/.gvm/scripts/gvm" ]]; then _had_u=0; case $- in *u*) _had_u=1;; esac; set +u; source "$HOME/.gvm/scripts/gvm"; (( _had_u )) && set -u; unset _had_u; fi'
  append_if_missing "$bashrc" 'if [[ -s "$HOME/.gvm/scripts/gvm" ]]; then _had_u=0; case $- in *u*) _had_u=1;; esac; set +u; source "$HOME/.gvm/scripts/gvm"; (( _had_u )) && set -u; unset _had_u; fi'

  # SDKMAN (safe even if user has `set -u` in their shell)
  append_if_missing "$zshrc" 'if [[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]]; then _had_u=0; case $- in *u*) _had_u=1;; esac; export ZSH_VERSION="${ZSH_VERSION-}"; export SDKMAN_OFFLINE_MODE="${SDKMAN_OFFLINE_MODE-false}"; set +u; source "$HOME/.sdkman/bin/sdkman-init.sh"; (( _had_u )) && set -u; unset _had_u; fi'
  append_if_missing "$bashrc" 'if [[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]]; then _had_u=0; case $- in *u*) _had_u=1;; esac; export ZSH_VERSION="${ZSH_VERSION-}"; export SDKMAN_OFFLINE_MODE="${SDKMAN_OFFLINE_MODE-false}"; set +u; source "$HOME/.sdkman/bin/sdkman-init.sh"; (( _had_u )) && set -u; unset _had_u; fi'

  # ~/.local/bin for pipx etc.
  append_if_missing "$zshrc" 'export PATH="$HOME/.local/bin:$PATH"'
  append_if_missing "$bashrc" 'export PATH="$HOME/.local/bin:$PATH"'

  # Colima
  append_if_missing "$zshrc" 'export COLIMA_VM="default"'
  append_if_missing "$zshrc" 'export COLIMA_VM_SOCKET="$HOME/.colima/${COLIMA_VM}/docker.sock"'
  append_if_missing "$bashrc" 'export COLIMA_VM="default"'
  append_if_missing "$bashrc" 'export COLIMA_VM_SOCKET="$HOME/.colima/${COLIMA_VM}/docker.sock"'

}
