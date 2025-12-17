#!/usr/bin/env bash
# Ensure this script is executable (useful when extracted from zip)
chmod u+x "$0" 2>/dev/null || true
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=lib/detect.sh
source "$ROOT_DIR/lib/detect.sh"
# shellcheck source=lib/pkgs.sh
source "$ROOT_DIR/lib/pkgs.sh"

# Make failures obvious: show file/line/command and stop immediately.
enable_error_trap

# modules
source "$ROOT_DIR/modules/python.sh"
source "$ROOT_DIR/modules/node_nvm.sh"
source "$ROOT_DIR/modules/go_gvm.sh"
source "$ROOT_DIR/modules/java_sdkman.sh"
source "$ROOT_DIR/modules/ansible.sh"
source "$ROOT_DIR/modules/containers.sh"
source "$ROOT_DIR/modules/macos_apps.sh"
source "$ROOT_DIR/modules/brewfile.sh"

usage() {
  cat <<'USAGE'
Bootstrap: macOS/ Linux (Debian/RHEL) laptop setup

Usage:
  ./bootstrap.sh [options]

Options:
  --only <list>      Run only selected modules (comma-separated).
                     Available: base,python,node,java,ansible,go,containers,macapps,brewfile
  --skip <list>      Skip selected modules (comma-separated).
                     Available: base,python,node,java,ansible,go,containers,macapps,brewfile
  --java <v1,v2>     Install two Java versions via SDKMAN (default: 17-tem,21-tem)
                     You can also use selectors like "latest" or "21" (best-effort -> 21-tem).
  --node <mode>      Node install mode via nvm (default: lts). Allowed: lts
  --ansible-version <v>  Ansible version (default: 2.8.12)
  --profile <name>   Profile preset. Allowed: work, personal (default: personal)
  --cask <list>      macOS apps to install via Homebrew Cask (comma-separated).
                     Note: magnet and runcat are installed via Mac App Store (mas) automatically.
                     Default (personal): dbeaver-community,arc,slack,cursor,iterm2,wireshark-app,wireshark-chmodbpf,visual-studio-code,obsidian,notion,offset-explorer,aldente,runcat,magnet,postman
                     Default (work): dbeaver-community,arc,slack,cursor,iterm2,wireshark-app,wireshark-chmodbpf,visual-studio-code,obsidian,notion,offset-explorer,aldente,runcat,magnet,postman,figma,zeplin
  --appdir <path>    Force cask apps into this directory (default: /Applications)
  --no-permission-guidance  Do not print macOS permission guidance after app installs
  --brewfile-export [path]  Export current Homebrew setup to Brewfile (default: Brewfile)
  --brewfile-import [path]  Import and install from Brewfile (default: Brewfile)
  --dry-run          Print what would run, but do not execute installs.
  -h, --help         Show this help.

Examples:
  ./bootstrap.sh
  ./bootstrap.sh --only base,python,node
  ./bootstrap.sh --skip go
  ./bootstrap.sh --java 17-tem,21-tem
  ./bootstrap.sh --java latest,17-tem
  ./bootstrap.sh --only macapps
  ./bootstrap.sh --only macapps --cask dbeaver-community,arc,slack

Notes:
  - macOS container runtime is Colima only.
  - Linux container runtime is docker-ce only.
USAGE
}

# ---------- argument parsing ----------
ONLY=""
SKIP=""
JAVA_PAIR="17-tem,21-tem"
NODE_MODE="lts"
ANSIBLE_VERSION="2.8.12"
PROFILE="personal"
APPDIR="/Applications"
PERMISSIONS_GUIDANCE="true"
CASKS_DEFAULT_WORK="dbeaver-community,arc,slack,cursor,iterm2,wireshark-app,wireshark-chmodbpf,visual-studio-code,obsidian,notion,offset-explorer,aldente,runcat,magnet,postman,figma,zeplin"
CASKS_DEFAULT_PERSONAL="dbeaver-community,arc,slack,cursor,iterm2,wireshark-app,wireshark-chmodbpf,visual-studio-code,obsidian,notion,offset-explorer,aldente,runcat,magnet,postman"
CASKS_SET="false"
CASKS="$CASKS_DEFAULT_PERSONAL"
BREWFILE_EXPORT=""
BREWFILE_IMPORT=""
DRY_RUN="false"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --only) ONLY="${2:-}"; shift 2 ;;
    --skip) SKIP="${2:-}"; shift 2 ;;
    --java) JAVA_PAIR="${2:-}"; shift 2 ;;
    --node) NODE_MODE="${2:-}"; shift 2 ;;
    --ansible-version) ANSIBLE_VERSION="${2:-}"; shift 2 ;;
    --cask) CASKS="${2:-}"; CASKS_SET="true"; shift 2 ;;
    --profile) PROFILE="${2:-}"; shift 2 ;;
    --appdir) APPDIR="${2:-}"; shift 2 ;;
    --no-permission-guidance) PERMISSIONS_GUIDANCE="false"; shift ;;
    --brewfile-export) BREWFILE_EXPORT="${2:-Brewfile}"; shift 2 ;;
    --brewfile-import) BREWFILE_IMPORT="${2:-Brewfile}"; shift 2 ;;
    --dry-run) DRY_RUN="true"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "Unknown option: $1. Use --help." ;;
  esac
done

IFS=',' read -r JAVA_V1 JAVA_V2 <<<"$JAVA_PAIR"
[[ -n "${JAVA_V1:-}" && -n "${JAVA_V2:-}" ]] || die "--java expects 'v1,v2' (e.g. 17-tem,21-tem)"


case "$PROFILE" in
  personal|work) : ;;
  "") PROFILE="personal" ;;
  *) die "--profile must be 'work' or 'personal' (got: $PROFILE)" ;;
esac

if [[ "$CASKS_SET" != "true" ]]; then
  if [[ "$PROFILE" == "work" ]]; then
    CASKS="$CASKS_DEFAULT_WORK"
  else
    CASKS="$CASKS_DEFAULT_PERSONAL"
  fi
fi

# (set casks from profile)

case "$NODE_MODE" in
  lts) : ;;
  *) die "--node only supports 'lts' for now." ;;
esac

# ---------- module selection ----------
AVAILABLE_MODULES=("base" "python" "node" "java" "ansible" "go" "containers" "macapps" "brewfile")

in_list() {
  local item="$1"; local list="$2"
  [[ -z "$list" ]] && return 1
  IFS=',' read -ra parts <<<"$list"
  for p in "${parts[@]}"; do
    [[ "$p" == "$item" ]] && return 0
  done
  return 1
}

should_run() {
  local m="$1"
  if [[ -n "$ONLY" ]]; then
    in_list "$m" "$ONLY" && return 0 || return 1
  fi
  if [[ -n "$SKIP" ]]; then
    in_list "$m" "$SKIP" && return 1 || return 0
  fi
  return 0
}

run_step() {
  local name="$1"; shift
  if [[ "$DRY_RUN" == "true" ]]; then
    log "[dry-run] would run: $name"
    return 0
  fi
  "$@"
}

main() {
  detect_os
  log "Detected: OS=$OS_NAME DISTRO=$DISTRO FAMILY=$FAMILY"

  if should_run "base"; then run_step "base" install_base_deps; else log "Skipping base"; fi
  if should_run "python"; then run_step "python" install_python_and_tools; else log "Skipping python"; fi
  if should_run "node"; then run_step "node" install_node_lts; else log "Skipping node"; fi
  if should_run "java"; then run_step "java" install_java_two_versions "$JAVA_V1" "$JAVA_V2"; else log "Skipping java"; fi
  if should_run "ansible"; then run_step "ansible" install_ansible "$ANSIBLE_VERSION"; else log "Skipping ansible"; fi
  if should_run "go"; then run_step "go" install_go_latest; else log "Skipping go"; fi
  if should_run "containers"; then run_step "containers" install_container_runtime; else log "Skipping containers"; fi
  if should_run "macapps"; then run_step "macapps" install_macos_apps "$CASKS" "$APPDIR" "$PERMISSIONS_GUIDANCE"; else log "Skipping macapps"; fi

  # Brewfile actions
  if [[ -n "$BREWFILE_EXPORT" || -n "$BREWFILE_IMPORT" ]]; then
    if [[ -n "$BREWFILE_EXPORT" ]]; then run_step "brewfile-export" brewfile_export "$BREWFILE_EXPORT"; fi
    if [[ -n "$BREWFILE_IMPORT" ]]; then run_step "brewfile-import" brewfile_import "$BREWFILE_IMPORT"; fi
  elif should_run "brewfile"; then
    # If user selected module without flags, default to exporting to Brewfile
    run_step "brewfile-export" brewfile_export "Brewfile"
  else
    log "Skipping brewfile"
  fi

  log "All done ✅"
  warn "새 터미널을 열면 nvm/gvm/sdkman PATH 초기화가 확실히 반영돼요."
}

main
