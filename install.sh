#!/usr/bin/env sh

set -eu

REPO_URL="https://github.com/Hyromy/dotfiles.git"
DOTFILES_DIR="/tmp/Hyromy-dotfiles"

if [ "$(id -u)" -eq 0 ]; then
    echo "Don't run install.sh as root (makepkg/yay will fail)." >&2
    exit 1
fi

if ! command -v git >/dev/null 2>&1; then
    sudo pacman -Sy --needed --noconfirm git < /dev/tty
fi

if [ -d "$DOTFILES_DIR/.git" ]; then
    git -C "$DOTFILES_DIR" pull --ff-only
else
    git clone "$REPO_URL" "$DOTFILES_DIR"
fi

exec bash "$DOTFILES_DIR/.scripts/run.sh" < /dev/tty
