#!/usr/bin/env bash

set -euo pipefail

mkdir -p \
    "$HOME/Pictures/"{Wallpapers,Screenshots,Pfp} \
    "$HOME/Videos/"{Recordings,Series} \
    "$HOME/Projects/"{Python,Node,Java,Rust,Others} \
    "$HOME/.ssh" \
    "$HOME/Documents/"{CAD,Notes,Office} \
    "$HOME/Documents/CAD/"{FreeCad,Orcaslicer} \
    "$HOME/Documents/Notes/"{ExcaliDraw,Obsidian} \
    "$HOME/Documents/Office/"{Word,Excel,PowerPoint} \

chmod 700 "$HOME/.ssh"
