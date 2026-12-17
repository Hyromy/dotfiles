#!/usr/bin/env bash

set -euo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
PKG_FILE="$DOTFILES_DIR/.packages/aur.txt"

[[ -f "$PKG_FILE" ]] || { echo "$PKG_FILE doesn't exist" >&2; exit 1; }

mapfile -t pkgs < <(grep -vE '^\s*#|^\s*$' "$PKG_FILE" || true)

if (( ${#pkgs[@]} > 0 )); then
    yay -S --needed --noconfirm \
        --answerclean None --answerdiff None --answeredit None --answerupgrade None \
        "${pkgs[@]}"
fi
