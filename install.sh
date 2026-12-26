#!/usr/bin/env bash
# Link these dotfiles into place. Safe to rerun; anything already there is kept as <name>.bak-<time>.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

link() {
  local src="$repo/$1" dest="$HOME/$2"
  if [ "$(readlink "$dest" 2>/dev/null)" = "$src" ]; then return; fi
  mkdir -p "$(dirname "$dest")"
  if [ -e "$dest" ] || [ -L "$dest" ]; then mv "$dest" "$dest.bak-$(date +%Y%m%d-%H%M%S)"; fi
  ln -s "$src" "$dest"
  echo "linked $dest"
}

link nvim .config/nvim
link .tmux.conf .tmux.conf
link tilix/catppuccin-mocha.json .config/tilix/schemes/catppuccin-mocha.json
