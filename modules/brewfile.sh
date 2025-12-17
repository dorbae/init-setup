#!/usr/bin/env bash
set -euo pipefail

brewfile_export() {
  local file="${1:-Brewfile}"

  if [[ "$FAMILY" != "macos" ]]; then
    log "Not macOS. Skipping Brewfile export."
    return 0
  fi

  log "Exporting Brewfile to: $file"
  # Include taps/casks/mas if available; overwrite for idempotency.
  brew bundle dump --file="$file" --force
  log "Brewfile exported: $file"
}

brewfile_import() {
  local file="${1:-Brewfile}"

  if [[ "$FAMILY" != "macos" ]]; then
    log "Not macOS. Skipping Brewfile import."
    return 0
  fi

  if [[ ! -f "$file" ]]; then
    die "Brewfile not found: $file"
  fi

  log "Importing Brewfile from: $file"
  brew bundle --file="$file"
  log "Brewfile import complete."
}
