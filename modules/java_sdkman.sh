#!/usr/bin/env bash
set -euo pipefail

strip_ansi() {
  # SDKMAN may emit ANSI colors in `sdk list` output. Strip them for parsing.
  sed -r 's/\x1B\[[0-9;]*[[:alpha:]]//g'
}

sdk_safe() {
  # Run SDKMAN in a "relaxed" shell context.
  # SDKMAN's own scripts are not always compatible with:
  #   - nounset (set -u)
  #   - pipefail (set -o pipefail)
  #   - errexit (set -e)
  # When those leak into the sourced SDKMAN functions, internal checks like
  # grep/no-match can hard-fail and bubble up as ERR.
  local old_opts old_err_trap rc
  old_opts="$(set +o)"

  # Our bootstrap installs a strict ERR trap for clear failures. SDKMAN's own
  # scripts intentionally use failing commands (e.g. grep with no match) as part
  # of control flow, which would trip that trap. Temporarily disable ERR trap.
  old_err_trap="$(trap -p ERR || true)"
  trap - ERR

  set +e
  set +u
  set +o pipefail

    unset ZSH_VERSION
  unset ZSH_NAME
  unset ZSH
  export SDKMAN_OFFLINE_MODE="${SDKMAN_OFFLINE_MODE-false}"
  export SDKMAN_DISABLE_AUTO_UPDATE="${SDKMAN_DISABLE_AUTO_UPDATE-false}"
  export SDKMAN_AUTO_ENV="${SDKMAN_AUTO_ENV-false}"

  # shellcheck disable=SC1090
  if [[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]]; then
    source "$HOME/.sdkman/bin/sdkman-init.sh"
  fi

  sdk "$@"
  rc=$?

  eval "$old_opts"
  # Restore previous ERR trap (if any)
  [[ -n "$old_err_trap" ]] && eval "$old_err_trap"
  return $rc
}

sdk_resolve_java_identifier() {
  # Resolve a user-friendly Java selector into an SDKMAN "Identifier".
  # Accepts:
  #   - latest                 -> latest stable java identifier
  #   - <major>-<vendor>       -> e.g. 17-tem, 21-tem, 22-graalce
  #   - <major>                -> e.g. 21 (best-effort, prefers temurin)
  #   - already-an-identifier  -> e.g. 21.0.5-tem
  local sel="${1:-}"

  # Already looks like an identifier: 21.0.5-tem, 8.0.432-amzn, etc.
  if [[ "$sel" =~ ^[0-9]+\.[0-9]+\.[0-9]+ ]]; then
    printf '%s' "$sel"
    return 0
  fi

  # Latest stable overall
  if [[ "$sel" == "latest" || -z "$sel" ]]; then
    local latest_id
    latest_id=""

    if sdk_safe latest java >/dev/null 2>&1; then
      # Usually prints something like: "Using java version 21.0.5-tem"
      latest_id="$(sdk_safe latest java 2>/dev/null | tr -d '\r' | awk '{print $NF}')"
      if [[ "$latest_id" =~ ^[0-9]+\.[0-9]+\.[0-9]+- ]]; then
        printf '%s' "$latest_id"
        return 0
      fi
    fi

    # Fallback: pick the first identifier from `sdk list java`.
    latest_id="$(
      sdk_safe list java 2>/dev/null | strip_ansi |
        grep -Eo '[0-9]+\.[0-9]+\.[0-9]+-[A-Za-z0-9]+' |
        head -n 1 || true
    )"
    if [[ -n "$latest_id" ]]; then
      printf '%s' "$latest_id"
      return 0
    fi
  fi

  # Major only: "21" -> prefer temurin if possible
  if [[ "$sel" =~ ^[0-9]+$ ]]; then
    sel="${sel}-tem"
  fi

  # Major-vendor: "17-tem"
  if [[ "$sel" =~ ^([0-9]+)-([a-zA-Z0-9]+)$ ]]; then
    local major="${BASH_REMATCH[1]}"
    local vendor="${BASH_REMATCH[2]}"

    # `sdk list java` tends to be sorted with newest first within a vendor.
    # We pick the first matching identifier like "17.x.y-vendor".
    # - Strip colors
    # - Keep only the identifier column (first token)
    # - Ignore EA builds when possible
    local id
    # SDKMAN's list output includes lots of formatting. Extract identifiers
    # by regex so it keeps working across formatting changes.
    id="$(
      sdk_safe list java 2>/dev/null | strip_ansi |
        grep -Eo "${major}\\.[0-9]+\\.[0-9]+-${vendor}" |
        head -n 1 || true
    )"

    if [[ -n "$id" ]]; then
      printf '%s' "$id"
      return 0
    fi

    # Fallback: some vendors use slightly different suffixes/aliases.
    id="$(
      sdk_safe list java 2>/dev/null | strip_ansi |
        grep -Eo "${major}\\.[0-9]+\\.[0-9]+-[a-zA-Z0-9]+" |
        head -n 1 || true
    )"
    if [[ -n "$id" ]]; then
      printf '%s' "$id"
      return 0
    fi
  fi

  # Last resort: return as-is and let SDKMAN validate.
  printf '%s' "$sel"
}

install_java_two_versions() {
  # v1/v2 may be:
  #   - full identifiers: 17.0.10-tem
  #   - selectors: 17-tem, 21-tem
  #   - latest
  local v1_raw="$1"
  local v2_raw="$2"

  if [[ -d "$HOME/.sdkman" ]]; then
    log "SDKMAN already installed."
  else
    log "Installing SDKMAN..."
    curl -fsSL "https://get.sdkman.io" | bash
  fi

  ensure_shell_init

  # Validate we can run SDKMAN now (without requiring a terminal restart).
  if ! sdk_safe version >/dev/null 2>&1; then
    die "sdk not available after install. Run: source ~/.sdkman/bin/sdkman-init.sh (or restart your terminal)"
  fi

  local v1 v2
  v1="$(sdk_resolve_java_identifier "$v1_raw")"
  v2="$(sdk_resolve_java_identifier "$v2_raw")"

  # Guard: never pass an empty version to `sdk install java`, because SDKMAN's
  # install script may reference $3 and will crash under nounset.
  [[ -n "$v1" ]] || v1="$(sdk_resolve_java_identifier latest)"
  [[ -n "$v2" ]] || v2="$(sdk_resolve_java_identifier latest)"

  log "Installing Java via SDKMAN: ${v1_raw} -> ${v1}, ${v2_raw} -> ${v2}"

  if ! sdk_safe install java "$v1"; then
    warn "Failed to install java '$v1' (from selector '$v1_raw'). Showing available versions for your platform..."
    sdk_safe list java | strip_ansi | sed -n '1,120p' || true
    die "Stop! java $v1_raw is not available on this platform. Try: sdk list java"
  fi
  if ! sdk_safe install java "$v2"; then
    warn "Failed to install java '$v2' (from selector '$v2_raw'). Showing available versions for your platform..."
    sdk_safe list java | strip_ansi | sed -n '1,120p' || true
    die "Stop! java $v2_raw is not available on this platform. Try: sdk list java"
  fi

  sdk_safe default java "$v1"
  log "Current Java: $(java -version 2>&1 | head -n 1)"
}
