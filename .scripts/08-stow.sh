#!/usr/bin/env bash

set -euo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

KEEP_DOTFILES="${KEEP_DOTFILES:-false}"

if [[ "$KEEP_DOTFILES" == "true" ]]; then
    # --- symlink mode: the clone must stay where it is -----------------------
    if ! command -v stow >/dev/null 2>&1; then
        sudo pacman -S --needed --noconfirm stow
    fi

    # Move any pre-existing real file out of the way so stow can link.
    # Stale symlinks (e.g. from an older clone) are removed instead.
    backup_if_real() {
        local target="$1"
        if [[ -L "$target" ]]; then
            local resolved
            resolved="$(readlink -f "$target" || true)"
            if [[ "$resolved" != "$DOTFILES_DIR"/* ]]; then
                rm -f "$target"
                echo "Removed stale symlink $target"
            fi
        elif [[ -e "$target" ]]; then
            mv "$target" "$target.bak"
            echo "Backed up $target -> $target.bak"
        fi
    }

    backup_if_real "$HOME/.zshrc"
    backup_if_real "$HOME/.p10k.zsh"
    backup_if_real "$HOME/.config/kitty/kitty.conf"

    cd "$DOTFILES_DIR"

    for pkg in zsh kitty; do
        [[ -d "$pkg" ]] && stow -v --restow -t "$HOME" "$pkg"
    done
else
    # --- copy mode (default): nothing may point back into the clone ---------
    # A symlink into a clone that is later deleted leaves a dangling ~/.zshrc,
    # and zsh then starts the first-run configuration wizard.
    copy_package() {
        local pkg="$1" f rel dest p part
        local -a parts

        while IFS= read -r -d '' f; do
            rel="${f#"$DOTFILES_DIR/$pkg"/}"
            dest="$HOME/$rel"

            # Old stow links (to a file, or folded to a whole directory) must go
            # first, or cp would write through them into the old clone.
            p="$HOME"
            IFS=/ read -ra parts <<<"$(dirname "$rel")"
            for part in "${parts[@]}"; do
                [[ "$part" == "." ]] && continue
                p="$p/$part"
                if [[ -L "$p" && "$(readlink "$p")" == *Hyromy-dotfiles* ]]; then
                    rm -f "$p"
                    echo "Removed stow link $p"
                fi
            done

            mkdir -p "$(dirname "$dest")"

            if [[ -L "$dest" ]]; then
                rm -f "$dest"
            elif [[ -e "$dest" ]] && ! cmp -s "$f" "$dest"; then
                mv "$dest" "$dest.bak"
                echo "Backed up $dest -> $dest.bak"
            fi

            cp -f "$f" "$dest"
            echo "Copied $rel"
        done < <(find "$DOTFILES_DIR/$pkg" -type f -print0)
    }

    for pkg in zsh kitty; do
        [[ -d "$DOTFILES_DIR/$pkg" ]] && copy_package "$pkg"
    done
fi

# Caelestia owns ~/.config/caelestia and rewrites these files on
# `caelestia update`, which would replace symlinks with real files.
# Copy them instead of stowing.
SRC_CAELESTIA="$DOTFILES_DIR/caelestia/.config/caelestia"
if [[ -d "$SRC_CAELESTIA" ]]; then
    mkdir -p "$HOME/.config/caelestia"
    shopt -s nullglob
    files=("$SRC_CAELESTIA"/*.lua "$SRC_CAELESTIA"/*.json)
    shopt -u nullglob
    if (( ${#files[@]} > 0 )); then
        cp -f "${files[@]}" "$HOME/.config/caelestia/"
        echo "Copied caelestia configs to ~/.config/caelestia"
    fi
fi
