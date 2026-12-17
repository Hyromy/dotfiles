#!/usr/bin/env sh

set -eu

REPO_URL="${DOTFILES_REPO:-https://github.com/Hyromy/dotfiles.git}"
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/.Hyromy-dotfiles}"

if [ "$(id -u)" -eq 0 ]; then
    echo "Don't run install.sh as root (makepkg/yay will fail)." >&2
    exit 1
fi

# A fresh ISO ships a stale keyring, which breaks the first upgrade.
# The single full upgrade happens in 02-mirrors.sh, after mirrors are refreshed.
sudo pacman -Sy --needed --noconfirm archlinux-keyring git < /dev/tty

if [ -d "$DOTFILES_DIR/.git" ]; then
    git -C "$DOTFILES_DIR" pull --ff-only
elif [ -e "$DOTFILES_DIR" ]; then
    echo "$DOTFILES_DIR exists but is not a git repo. Move it away and retry." >&2
    exit 1
else
    git clone "$REPO_URL" "$DOTFILES_DIR"
fi

exec bash "$DOTFILES_DIR/.scripts/run.sh" < /dev/tty
