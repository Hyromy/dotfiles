#!/usr/bin/env bash

set -euo pipefail

if command -v yay >/dev/null 2>&1; then
    exit 0
fi

sudo pacman -S --needed --noconfirm base-devel git

BUILD_DIR="$(mktemp -d /tmp/yay-bin.XXXXXX)"
trap 'rm -rf "$BUILD_DIR"' EXIT

git clone https://aur.archlinux.org/yay-bin.git "$BUILD_DIR"
(cd "$BUILD_DIR" && makepkg -si --noconfirm)
