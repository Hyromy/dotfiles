#!/usr/bin/env bash

set -euo pipefail

sudo pacman -S --needed --noconfirm hyprland
yay -S --needed --noconfirm caelestia-cli
caelestia install
