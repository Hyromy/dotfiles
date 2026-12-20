#!/usr/bin/env bash

set -euo pipefail

# Older installs cloned the repo to ~/.Hyromy-dotfiles and symlinked the configs
# into it. In copy mode (default) nothing needs that clone any more, so remove it,
# but only when that cannot lose work.

[[ "${KEEP_DOTFILES:-false}" == "true" ]] && exit 0

LEGACY="$HOME/.Hyromy-dotfiles"
[[ -d "$LEGACY/.git" ]] || exit 0
[[ "$LEGACY" != "${DOTFILES_DIR:-}" ]] || exit 0

if find "$HOME" -xdev -maxdepth 3 -type l -lname '*Hyromy-dotfiles*' -print -quit 2>/dev/null | grep -q .; then
    echo "Keeping $LEGACY: some symlinks still point into it." >&2
    exit 0
fi

if [[ -n "$(git -C "$LEGACY" status --porcelain 2>/dev/null)" ]]; then
    echo "Keeping $LEGACY: it has uncommitted changes." >&2
    exit 0
fi

if ! unpushed="$(git -C "$LEGACY" log --oneline '@{u}..' 2>/dev/null)" || [[ -n "$unpushed" ]]; then
    echo "Keeping $LEGACY: it has unpushed commits or no upstream to compare with." >&2
    exit 0
fi

rm -rf "$LEGACY"
echo "Removed $LEGACY"
