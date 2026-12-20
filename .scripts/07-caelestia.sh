#!/usr/bin/env bash

set -euo pipefail

# hyprland + caelestia-cli come from the package lists.
# --noconfirm keeps it unattended. fish/foot are disabled because this setup
# uses zsh + kitty, and firefox because zen is the browser. The discord
# component only installs equibop, and the official client is used instead.
caelestia install \
    --noconfirm \
    --aur-helper yay \
    --enable-components spotify,zen,uwsm \
    --disable-components fish,foot,firefox

# `caelestia install` always backs up ~/.config (no flag to skip it).
# On a fresh install that backup is just the empty default config.
if [[ "${CAELESTIA_KEEP_BACKUP:-false}" != "true" && -d "$HOME/.config.bak" ]]; then
    rm -rf "$HOME/.config.bak"
    echo "Removed ~/.config.bak"
fi
