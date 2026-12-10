#!/bin/bash
#
# install.sh -- set up a Debian box the way I like it.
#
# Idempotent: every step checks its own precondition first, so running this
# again does no work and changes nothing.
#
# Works whether invoked as root or with sudo, and from any clone location.
#
set -euo pipefail

# The repo root is wherever this script lives.
DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# If run through sudo, target the invoking user's home, not root's.
TARGET_USER="${SUDO_USER:-$(id -un)}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

# Tools I actually use, and the dotfiles this script manages.
TOOLS=(git micro tmux)
DOTFILES=(.bashrc)

log() { printf '==> %s\n' "$*"; }

# Run a command as root: sudo only when we are not root already.
as_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  else
    sudo "$@"
  fi
}

install_tools() {
  local tool
  local missing=()

  for tool in "${TOOLS[@]}"; do
    if ! dpkg -s "$tool" >/dev/null 2>&1; then
      missing+=("$tool")
    fi
  done

  if [ "${#missing[@]}" -eq 0 ]; then
    log "all tools already installed"
    return 0
  fi

  log "installing: ${missing[*]}"
  as_root apt-get update -qq
  as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${missing[@]}"
}

link_dotfiles() {
  local file src dest backup

  for file in "${DOTFILES[@]}"; do
    src="${DOTFILES_DIR}/${file}"
    dest="${TARGET_HOME}/${file}"

    if [ ! -f "$src" ]; then
      log "skip ${file}: ${src} not found"
      continue
    fi

    if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
      log "${dest} already linked"
      continue
    fi

    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
      backup="${dest}.bak.$(date +%Y%m%d%H%M%S)"
      cp -a "$dest" "$backup"
      log "backed up existing ${dest}"
    fi

    ln -sfn "$src" "$dest"
    log "linked ${dest} -> ${src}"
  done
}

main() {
  log "dotfiles: ${DOTFILES_DIR} (target: ${TARGET_USER})"
  install_tools
  link_dotfiles
  log "done"
}

main "$@"
