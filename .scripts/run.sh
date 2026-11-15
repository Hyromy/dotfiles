#!/usr/bin/env bash

set -euo pipefail

export DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export CONFIG_FILE="/tmp/hyromy-dotfiles.env"
SCRIPTS_DIR="$DOTFILES_DIR/.scripts"
SUDO_PID=""

cleanup() {
    if [[ -n "$SUDO_PID" ]]; then
        kill "$SUDO_PID" 2>/dev/null || true
    fi
    rm -f "$CONFIG_FILE"
}
trap cleanup EXIT

mapfile -t scripts < <(
    find "$SCRIPTS_DIR" -maxdepth 1 -type f -name '[0-9][0-9]-*.sh' | LC_ALL=C sort
)

if (( ${#scripts[@]} == 0 )); then
    echo "No scripts [0-9][0-9]-*.sh found in $SCRIPTS_DIR" >&2
    exit 1
fi

for script in "${scripts[@]}"; do
    echo -e "\n==> $(basename "$script")"
    bash "$script"

    if [[ -f "$CONFIG_FILE" ]]; then
        set -a
        source "$CONFIG_FILE"
        set +a
    fi

    if [[ -z "$SUDO_PID" && "${START_SUDO:-false}" == "true" ]]; then
        sudo -v
        (
            while kill -0 "$$" 2>/dev/null; do
                sudo -n true || exit 0
                sleep 50
            done
        ) 2>/dev/null &
        SUDO_PID=$!
    fi
done

echo -e "\n==> Done. Restart to apply all changes."
