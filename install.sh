#!/usr/bin/env bash

set -eu

REPO_URL="${DOTFILES_REPO:-https://github.com/Hyromy/dotfiles.git}"
# false (default): clone to a temp dir, copy the configs into $HOME, delete the clone.
# true: keep the clone in DOTFILES_DIR and symlink the configs with stow.
KEEP_DOTFILES="${KEEP_DOTFILES:-false}"
FIX_BOOTLOADER="${FIX_BOOTLOADER:-auto}"

if [ "$(id -u)" -eq 0 ]; then
    echo "Don't run install.sh as root (makepkg/yay will fail)." >&2
    exit 1
fi

# On the live ISO right after archinstall, $HOME is the live environment and
# installing here would be wrong. Point at the bootloader fix instead.
if [ -d /run/archiso ] && ! grep -qsE '^[^#]+[[:space:]]+/[[:space:]]' /etc/fstab; then
    echo "You are on the live ISO, not inside the installed system." >&2
    echo >&2
    if [ -d /mnt/etc ]; then
        echo "archinstall left the new system mounted at /mnt. Repair the bootloader with:" >&2
        echo >&2
        echo "  sudo FIX_BOOTLOADER=true bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Hyromy/dotfiles/main/.scripts/00-bootloader.sh)\"" >&2
        echo >&2
        echo "Then, to finish the desktop install:" >&2
        echo "  arch-chroot /mnt" >&2
        echo "  su - <your-user>" >&2
        echo "  curl -fsSL https://raw.githubusercontent.com/Hyromy/dotfiles/main/install.sh | bash" >&2
    else
        echo "Finish archinstall first, then chroot into the new system and rerun this." >&2
    fi
    exit 1
fi

# The bootloader step (00-bootloader.sh) runs as root unless FIX_BOOTLOADER=false;
# fail early with clear instructions if the
# current user cannot elevate (e.g. not in wheel).
if [ "$FIX_BOOTLOADER" != "false" ] && ! sudo -v; then
    cat >&2 <<'EOF'
The bootloader step needs sudo, but this user cannot use it.

Either add the user to wheel:
  su -
  usermod -aG wheel <user>

Or skip the bootloader step (Linux-only machines do not need it):
  FIX_BOOTLOADER=false ./install.sh

Or run the bootloader fix as root first, then rerun install.sh:
  sudo FIX_BOOTLOADER=true bash -c "$(curl -fsSL https://raw.githubusercontent.com/Hyromy/dotfiles/main/.scripts/00-bootloader.sh)"
EOF
    exit 1
fi

# A fresh ISO ships a stale keyring, which breaks the first upgrade.
# The single full upgrade happens in 02-mirrors.sh, after mirrors are refreshed.
sudo pacman -Sy --needed --noconfirm archlinux-keyring git

if [ "$KEEP_DOTFILES" = "true" ]; then
    DOTFILES_DIR="${DOTFILES_DIR:-$HOME/.Hyromy-dotfiles}"
    if [ -d "$DOTFILES_DIR/.git" ]; then
        git -C "$DOTFILES_DIR" pull --ff-only
    elif [ -e "$DOTFILES_DIR" ]; then
        echo "$DOTFILES_DIR exists but is not a git repo. Move it away and retry." >&2
        exit 1
    else
        git clone "$REPO_URL" "$DOTFILES_DIR"
    fi
else
    DOTFILES_DIR="$(mktemp -d "${TMPDIR:-/tmp}/Hyromy-dotfiles.XXXXXX")"
    trap 'rm -rf "$DOTFILES_DIR"' EXIT
    git clone --depth 1 "$REPO_URL" "$DOTFILES_DIR"
fi
export DOTFILES_DIR KEEP_DOTFILES

# Not `exec`: the EXIT trap above must still run to delete the temp clone.
bash "$DOTFILES_DIR/.scripts/run.sh" < /dev/tty
