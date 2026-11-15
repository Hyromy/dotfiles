#!/usr/bin/env bash

set -euo pipefail

[[ "${DO_MIRRORS:-true}" == "true" ]] || exit 0

LATEST="${MIRROR_LATEST:-20}"
AGE="${MIRROR_AGE:-12}"

sudo pacman -Syu --needed --noconfirm reflector
sudo reflector --protocol https --latest "$LATEST" --age "$AGE" --sort rate --save /etc/pacman.d/mirrorlist
