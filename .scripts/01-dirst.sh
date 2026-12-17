#!/usr/bin/env bash

set -euo pipefail

mkdir -p \
    "$HOME/Pictures/Wallpapers" \
    "$HOME/Pictures/Screenshots" \
    "$HOME/Videos/Recordings" \
    "$HOME/Projects/"{Python,Node,Java,Rust,Others} \
    "$HOME/.ssh"

chmod 700 "$HOME/.ssh"
