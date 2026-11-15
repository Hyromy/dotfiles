#!/usr/bin/env bash

set -euo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
DOTFILES_TARGET="${DOTFILES_TARGET:-$HOME/.dotfiles}"

if ! command -v stow >/dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm stow
fi

if [[ "$DOTFILES_DIR" != "$DOTFILES_TARGET" ]]; then
    if [[ -d "$DOTFILES_TARGET/.git" ]]; then
        echo "Aviso: $DOTFILES_TARGET ya es un repo git; se usa esa copia sin sobrescribir."
    else
        mkdir -p "$DOTFILES_TARGET"
        cp -a "$DOTFILES_DIR/." "$DOTFILES_TARGET/"
    fi
fi

cd "$DOTFILES_TARGET"

if [[ "${STOW_CLEAN:-true}" == "true" ]]; then
    rm -f "$HOME/.zshrc"
    rm -f "$HOME/.config/caelestia/"{hypr-vars.lua,hypr-user.lua,shell.json,cli.json}
fi

for pkg in zsh kitty caelestia xdg; do
    if [[ -d "$DOTFILES_TARGET/$pkg" ]]; then
        stow -v --restow -t "$HOME" "$pkg"
    fi
done
