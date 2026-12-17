#!/usr/bin/env bash

set -euo pipefail

# Reinstall/update bootloader after archinstall.
# Runs inside the fresh install (not chroot), so we use the live system's tools
# targeting the installed system's partitions.

# Only run if explicitly enabled (opt-in, since it's destructive if partitions are wrong)
[[ "${FIX_BOOTLOADER:-false}" == "true" ]] || {
    echo "FIX_BOOTLOADER not set to true, skipping bootloader fix."
    echo "To enable: export FIX_BOOTLOADER=true"
    exit 0
}

# Detect root and EFI partitions
ROOT_PART="${ROOT_PART:-}"
EFI_PART="${EFI_PART:-}"

if [[ -z "$ROOT_PART" || -z "$EFI_PART" ]]; then
    echo "ERROR: ROOT_PART and EFI_PART must be set." >&2
    echo "Example: ROOT_PART=/dev/nvme0n1p2 EFI_PART=/dev/nvme0n1p1 FIX_BOOTLOADER=true ./00-bootloader.sh" >&2
    echo "Find them with: lsblk -f" >&2
    exit 1
fi

MNT="/mnt/bootloader-fix"

echo "Creating mount point $MNT"
sudo mkdir -p "$MNT"

echo "Mounting $ROOT_PART on $MNT"
sudo mount "$ROOT_PART" "$MNT"

echo "Mounting $EFI_PART on $MNT/boot/efi"
sudo mkdir -p "$MNT/boot/efi"
sudo mount "$EFI_PART" "$MNT/boot/efi"

# Bind mounts for chroot
for d in dev proc sys run; do
    sudo mount --rbind "/$d" "$MNT/$d"
    sudo mount --make-rslave "$MNT/$d"
done

cleanup() {
    echo "Unmounting..."
    for d in dev proc sys run; do
        sudo umount -R "$MNT/$d" 2>/dev/null || true
    done
    sudo umount "$MNT/boot/efi" 2>/dev/null || true
    sudo umount "$MNT" 2>/dev/null || true
}
trap cleanup EXIT

# Detect which bootloader is configured in the installed system
BOOTLOADER=""
if [[ -f "$MNT/etc/default/grub" ]] || [[ -d "$MNT/boot/grub" ]]; then
    BOOTLOADER="grub"
elif [[ -d "$MNT/boot/loader" ]] || [[ -f "$MNT/etc/kernel/install.conf" ]]; then
    BOOTLOADER="systemd-boot"
else
    echo "No bootloader detected in installed system. Defaulting to GRUB."
    BOOTLOADER="grub"
fi

echo "Detected bootloader: $BOOTLOADER"

# Install required packages in the target system
sudo arch-chroot "$MNT" pacman -Sy --needed --noconfirm grub efibootmgr os-prober

if [[ "$BOOTLOADER" == "grub" ]]; then
    echo "Reinstalling GRUB..."
    sudo arch-chroot "$MNT" grub-install \
        --target=x86_64-efi \
        --efi-directory=/boot/efi \
        --bootloader-id=GRUB \
        --recheck

    # Enable os-prober for Windows detection
    sudo sed -i 's/^#GRUB_DISABLE_OS_PROBER=false/GRUB_DISABLE_OS_PROBER=false/' "$MNT/etc/default/grub"
    echo "GRUB_DISABLE_OS_PROBER=false" | sudo tee -a "$MNT/etc/default/grub" >/dev/null

    echo "Regenerating GRUB config..."
    sudo arch-chroot "$MNT" grub-mkconfig -o /boot/grub/grub.cfg

elif [[ "$BOOTLOADER" == "systemd-boot" ]]; then
    echo "Reinstalling systemd-boot..."
    sudo arch-chroot "$MNT" bootctl install --path=/boot/efi

    # Ensure kernel entries exist
    sudo arch-chroot "$MNT" kernel-install add "$(uname -r)" "/boot/vmlinuz-linux" 2>/dev/null || true

    # Regenerate entries
    sudo arch-chroot "$MNT" bootctl update 2>/dev/null || true
fi

# Run os-prober to detect Windows (works for both)
echo "Running os-prober..."
sudo arch-chroot "$MNT" os-prober || true

echo "Bootloader fix complete."
