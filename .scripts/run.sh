#!/usr/bin/env bash

set -euo pipefail

export DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPTS_DIR="$DOTFILES_DIR/.scripts"
SUDO_PID=""

cleanup() {
    [[ -n "$SUDO_PID" ]] && kill "$SUDO_PID" 2>/dev/null || true
}
trap cleanup EXIT

mapfile -t scripts < <(
    find "$SCRIPTS_DIR" -maxdepth 1 -type f -name '[0-9][0-9]-*.sh' | LC_ALL=C sort
)

if (( ${#scripts[@]} == 0 )); then
    echo "No scripts [0-9][0-9]-*.sh found in $SCRIPTS_DIR" >&2
    exit 1
fi

# Ask for the sudo password once, then keep the timestamp fresh.
# Redirect the keepalive's stdio so it never holds the caller's pipe open.
sudo -v
(
    while kill -0 "$$" 2>/dev/null; do
        sudo -n true 2>/dev/null || exit 0
        sleep 50
    done
) >/dev/null 2>&1 &
SUDO_PID=$!

for script in "${scripts[@]}"; do
    echo -e "\n==> $(basename "$script")"
    bash "$script"
done

echo -e "\n==> Done. Restart to apply all changes."
