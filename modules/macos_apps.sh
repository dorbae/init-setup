#!/usr/bin/env bash
set -euo pipefail

print_macos_permissions_guidance() {
  cat <<'TXT'

macOS permissions / follow-up (some apps need this) 🔐
1) Wireshark
   - Open Wireshark once and follow any prompts for packet-capture helpers.
   - If capture isn't working, check System Settings -> Privacy & Security for any prompts or blocks.

2) Magnet
   - Needs Accessibility permission for global window shortcuts.
   - System Settings -> Privacy & Security -> Accessibility -> enable "Magnet".

3) AlDente
   - Battery / charging controls may require a helper and permissions.
   - Open AlDente and follow in-app setup prompts (it will guide you to the right toggles).

Tip: After granting permissions, you may need to quit and reopen the app.
TXT
}

install_macos_apps() {
  local casks_csv="${1:-}"
  local appdir="${2:-/Applications}"
  local guidance="${3:-true}"

  if [[ "$FAMILY" != "macos" ]]; then
    log "Not macOS. Skipping macOS apps."
    return 0
  fi

  if [[ -z "$casks_csv" ]]; then
    log "No casks specified. Skipping macOS apps."
    return 0
  fi

  IFS=',' read -ra casks <<<"$casks_csv"

  # Some apps are distributed via the Mac App Store only (or are nicer to keep there).
  # We keep them in the same --cask list for convenience, but route them through `mas`.
  #
  # NOTE: macOS ships Bash 3.2 by default, which does NOT support associative arrays.
  # So we use a small lookup function instead of `declare -A`.
  mas_id_for_app() {
    local name="${1:-}"
    case "$name" in
      magnet) echo "441258766" ;;  # Magnet
      runcat) echo "1429033973" ;;  # RunCat
      *) echo "" ;;
    esac
  }

  log "Installing macOS applications (Homebrew Cask + Mac App Store via mas)..."
  log "Requested apps: ${casks_csv}"
  log "Cask app install directory: ${appdir}"


  # Split requests into: casks vs mas app IDs
  local mas_ids=()
  local cask_names=()
  for c in "${casks[@]}"; do
    [[ -z "$c" ]] && continue
    # normalize to lowercase for matching
    local lc
    lc="$(echo "$c" | tr '[:upper:]' '[:lower:]')"
    local mas_id
    mas_id="$(mas_id_for_app "$lc")"
    if [[ -n "$mas_id" ]]; then
      mas_ids+=("$mas_id")
    else
      cask_names+=("$c")
    fi
  done

  # ---- Mac App Store installs (mas) ----
  if [[ ${#mas_ids[@]} -gt 0 ]]; then
    if ! command -v mas >/dev/null 2>&1; then
      log "Installing 'mas' (Mac App Store CLI) via Homebrew..."
      brew install mas
    fi

    # If not signed in, mas install will fail. We print a helpful message up-front.
    if ! mas account >/dev/null 2>&1; then
      warn "You appear to be signed out of the Mac App Store."
      warn "Open the App Store app and sign in, then re-run bootstrap (mas installs need an active account)."
    fi

    local mas_installed
    mas_installed="$(mas list 2>/dev/null | awk '{print $1}' || true)"

    for id in "${mas_ids[@]}"; do
      if echo "$mas_installed" | grep -Fxq "$id"; then
        log "Mac App Store app already installed (id): $id"
      else
        log "Installing Mac App Store app (id): $id"
        mas install "$id"
      fi
    done
  fi

  # ---- Homebrew Cask installs ----
  if [[ ${#cask_names[@]} -gt 0 ]]; then
    local installed
    installed="$(brew list --cask 2>/dev/null || true)"

    # Resolve known cask conflicts up-front so a single conflict doesn't abort
    # the whole bootstrap run.
    # Example: wireshark-chmodbpf conflicts with wireshark-app.
    # We won't uninstall anything automatically; we just skip the conflicting
    # request and explain what to do if you really want it.
    resolve_cask_conflicts() {
      local -a in=("$@")
      local -a out=()
      local has_wifi_app="false"
      local has_wifi_chmod="false"

      # Check whether either side is already installed
      if echo "$installed" | grep -Fxq "wireshark-app"; then has_wifi_app="true"; fi
      if echo "$installed" | grep -Fxq "wireshark-chmodbpf"; then has_wifi_chmod="true"; fi

      # Check whether either side is requested for installation
      for x in "${in[@]}"; do
        [[ "$x" == "wireshark-app" ]] && has_wifi_app="true"
        [[ "$x" == "wireshark-chmodbpf" ]] && has_wifi_chmod="true"
      done

      for x in "${in[@]}"; do
        if [[ "$x" == "wireshark-chmodbpf" && "$has_wifi_app" == "true" ]]; then
          # IMPORTANT: emit warnings to stderr so they don't get captured as "cask names"
          # when we read the filtered list from resolve_cask_conflicts.
          warn "Skipping 'wireshark-chmodbpf' because it conflicts with 'wireshark-app'." >&2
          warn "If you want wireshark-chmodbpf, uninstall wireshark-app first: brew uninstall --cask wireshark-app" >&2
          continue
        fi
        if [[ "$x" == "wireshark-app" && "$has_wifi_chmod" == "true" ]]; then
          warn "Skipping 'wireshark-app' because it conflicts with 'wireshark-chmodbpf'." >&2
          warn "If you want wireshark-app, uninstall wireshark-chmodbpf first: brew uninstall --cask wireshark-chmodbpf" >&2
          continue
        fi
        out+=("$x")
      done

      printf '%s\n' "${out[@]}"
    }

    local to_install=()
    for c in "${cask_names[@]}"; do
      if echo "$installed" | grep -Fxq "$c"; then
        log "Cask already installed: $c"
      else
        to_install+=("$c")
      fi
    done

    # Remove (skip) known-conflicting casks so brew doesn't abort the whole batch.
    if [[ ${#to_install[@]} -gt 0 ]]; then
      # NOTE: Avoid process substitution (< <(...)) for maximum compatibility with macOS's
      # default bash (3.2). Some environments invoke modules via shells that choke on it.
      local filtered=()
      local line
      local tmp
      tmp="$(mktemp -t bootstrap.caskconflicts.XXXXXX)"
      resolve_cask_conflicts "${to_install[@]}" >"$tmp"
      while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        filtered+=("$line")
      done <"$tmp"
      rm -f "$tmp"
      to_install=("${filtered[@]}")
    fi

    if [[ ${#to_install[@]} -eq 0 ]]; then
      log "All requested casks already installed."
    else
      log "Installing missing casks: ${to_install[*]}"
      # Install one-by-one so a single transient download failure doesn't mask which cask failed.
      # Retry downloads (common for large DMGs like Offset Explorer) before failing fast.
      for c in "${to_install[@]}"; do
        log "Installing cask: $c"
        local attempt=1
        while true; do
          # Homebrew supports retries via env var; keep it scoped to this invocation.
          if HOMEBREW_CURL_RETRIES="${HOMEBREW_CURL_RETRIES:-5}" brew install --cask --appdir="$appdir" "$c"; then
            break
          fi
          if [[ $attempt -ge 3 ]]; then
            echo "[ERR ] Failed to install cask: $c" >&2
            return 1
          fi
          warn "Retrying cask install: $c (attempt $((attempt+1))/3)..." >&2
          sleep $((attempt * 2))
          attempt=$((attempt + 1))
        done
      done
    fi
  fi

  if [[ "$guidance" == "true" ]]; then
    print_macos_permissions_guidance
  fi
}
