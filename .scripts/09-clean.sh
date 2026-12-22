#!/usr/bin/env bash

set -euo pipefail

# Removes apps that were pulled in by archinstall/caelestia but are not used here.
# A package is only removed when nothing else depends on it; otherwise it is
# left installed and 10-launcher.sh just hides it from the launcher.
#
# Also keep 07-caelestia.sh in sync: caelestia's `firefox` and `discord`
# components reinstall firefox/equibop on every `caelestia install`.

[[ "${DO_CLEAN:-true}" == "true" ]] || exit 0

PACKAGES=(
    htop        # btop is used instead
    dolphin     # thunar is the file manager (caelestia's default)
    firefox     # zen-browser is the browser
    equibop     # official discord client is used
    equibop-bin
    fontforge   # orphan makedepend (e.g. of ttf-monocraft-git); not used
    vim   
)

# Thunar must exist before dolphin goes away.
if ! pacman -Qq | grep -Fxq thunar; then
    sudo pacman -S --needed --noconfirm thunar
fi

# `pacman -Q <name>` also matches packages that *provide* <name> (equibop-bin
# provides equibop), and `pacman -R` then fails with "target not found".
# Compare against the exact installed names instead.
installed="$(pacman -Qq)"

to_remove=()
for pkg in "${PACKAGES[@]}"; do
    grep -Fxq -- "$pkg" <<<"$installed" || continue

    required_by="$(LC_ALL=C pacman -Qi "$pkg" | sed -n 's/^Required By *: *//p' | head -n1)"
    if [[ "$required_by" != "None" ]]; then
        echo "Keeping $pkg (required by: $required_by); it will only be hidden."
        continue
    fi
    to_remove+=("$pkg")
done

if (( ${#to_remove[@]} > 0 )); then
    echo "Removing: ${to_remove[*]}"
    sudo pacman -Rns --noconfirm "${to_remove[@]}"
else
    echo "Nothing to remove."
fi
