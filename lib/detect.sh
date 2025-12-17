#!/usr/bin/env bash
set -euo pipefail

OS_NAME=""
DISTRO=""
FAMILY=""

detect_os() {
  OS_NAME="$(uname -s)"

  if [[ "$OS_NAME" == "Darwin" ]]; then
    DISTRO="macos"
    FAMILY="macos"
    return
  fi

  if [[ "$OS_NAME" != "Linux" ]]; then
    die "Unsupported OS: $OS_NAME"
  fi

  DISTRO="linux"
  FAMILY="linux"

  if [[ -f /etc/os-release ]]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    case "${ID:-}" in
      ubuntu|debian) DISTRO="$ID"; FAMILY="debian" ;;
      rhel|centos|fedora|rocky|almalinux|ol) DISTRO="$ID"; FAMILY="rhel" ;;
      *)
        if [[ "${ID_LIKE:-}" == *"debian"* ]]; then
          FAMILY="debian"
        elif [[ "${ID_LIKE:-}" == *"rhel"* ]] || [[ "${ID_LIKE:-}" == *"fedora"* ]]; then
          FAMILY="rhel"
        fi
        ;;
    esac
  fi
}
