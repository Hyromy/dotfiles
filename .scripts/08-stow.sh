#!/usr/bin/env bash

set -euo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

if ! command -v stow >/dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm stow
fi

# Move any pre-existing real file out of the way so stow can link.
# Stale symlinks (e.g. from an older clone) are removed instead.
backup_if_real() {
    local target="$1"
    if [[ -L "$target" ]]; then
        local resolved
        resolved="$(readlink -f "$target" || true)"
        if [[ "$resolved" != "$DOTFILES_DIR"/* ]]; then
            rm -f "$target"
            echo "Removed stale symlink $target"
        fi
    elif [[ -e "$target" ]]; then
        mv "$target" "$target.bak"
        echo "Backed up $target -> $target.bak"
    fi
}

backup_if_real "$HOME/.zshrc"
backup_if_real "$HOME/.p10k.zsh"
backup_if_real "$HOME/.config/kitty/kitty.conf"

cd "$DOTFILES_DIR"

for pkg in zsh kitty; do
    [[ -d "$pkg" ]] && stow -v --restow -t "$HOME" "$pkg"
done

# Caelestia owns ~/.config/caelestia and rewrites these files on
# `caelestia update`, which would replace symlinks with real files.
# Copy them instead of stowing.
SRC_CAELESTIA="$DOTFILES_DIR/caelestia/.config/caelestia"
if [[ -d "$SRC_CAELESTIA" ]]; then
    mkdir -p "$HOME/.config/caelestia"
    shopt -s nullglob
    files=("$SRC_CAELESTIA"/*.lua "$SRC_CAELESTIA"/*.json)
    shopt -u nullglob
    if (( ${#files[@]} > 0 )); then
        cp -f "${files[@]}" "$HOME/.config/caelestia/"
        echo "Copied caelestia configs to ~/.config/caelestia"
    fi
fi
