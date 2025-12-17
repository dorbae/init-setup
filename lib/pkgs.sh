#!/usr/bin/env bash
set -euo pipefail

apt_install() {
  sudo apt-get update -y
  sudo apt-get install -y "$@"
}

dnf_install() {
  if has dnf; then
    sudo dnf install -y "$@"
  elif has yum; then
    sudo yum install -y "$@"
  else
    die "Neither dnf nor yum found."
  fi
}

brew_install() {
  if ! has brew; then
    log "Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [[ -x /opt/homebrew/bin/brew ]]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [[ -x /usr/local/bin/brew ]]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
  fi
  brew update
  brew install "$@"
}

install_base_deps() {
  log "Installing base deps..."
  case "$FAMILY" in
    macos)
      brew_install git curl unzip jq ca-certificates coreutils gnu-sed gawk
      ;;
    debian)
      apt_install ca-certificates curl git unzip jq build-essential pkg-config gnupg
      ;;
    rhel)
      dnf_install ca-certificates curl git unzip jq make gcc gcc-c++ pkgconf-pkg-config
      ;;
    *)
      die "Unknown family: $FAMILY"
      ;;
  esac
}
