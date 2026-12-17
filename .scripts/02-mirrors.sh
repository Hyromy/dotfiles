#!/usr/bin/env bash

set -euo pipefail

if [[ "${DO_MIRRORS:-true}" == "true" ]]; then
    LATEST="${MIRROR_LATEST:-20}"
    AGE="${MIRROR_AGE:-12}"

    sudo pacman -Sy --needed --noconfirm reflector
    sudo reflector --protocol https --latest "$LATEST" --age "$AGE" --sort rate --save /etc/pacman.d/mirrorlist
fi

# Single full upgrade for the whole run; later steps use -S --needed.
sudo pacman -Syu --noconfirm
