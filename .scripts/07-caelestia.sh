#!/usr/bin/env bash

set -euo pipefail

# hyprland + caelestia-cli come from the package lists.
# --noconfirm keeps it unattended; fish/foot are disabled because this setup
# uses zsh + kitty.
caelestia install \
    --noconfirm \
    --aur-helper yay \
    --enable-components spotify,discord,zen,uwsm \
    --disable-components fish,foot

# `caelestia install` always backs up ~/.config (no flag to skip it).
# On a fresh install that backup is just the empty default config.
if [[ "${CAELESTIA_KEEP_BACKUP:-false}" != "true" && -d "$HOME/.config.bak" ]]; then
    rm -rf "$HOME/.config.bak"
    echo "Removed ~/.config.bak"
fi
