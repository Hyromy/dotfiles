#!/usr/bin/env bash
#
# Reinstall/repair GRUB after archinstall, safely, including dual-boot with Windows.
#
# Contexts:
#   direct  - running inside the installed system (or its chroot)
#   mnt     - live ISO right after archinstall (/mnt holds the new system)
#   manual  - live ISO with ROOT_PART set; the script mounts it itself
#
# Modes (FIX_BOOTLOADER):
#   auto  (default) - repair only when another OS is detected (dual-boot);
#                     on a Linux-only machine the step is skipped.
#   true            - always repair.
#   false           - never repair.
#
# Safety: partitions are never guessed. The ESP is identified by its GPT type
# GUID and must be vfat. Nothing outside the ESP and /boot/grub is written.

ESP_GUID="c12a7328-f81f-11d2-ba4b-00a0c93ec93b"
MNT_BASE="/mnt/bootloader-fix"

# Global so the EXIT trap can still see it after main() returns.
MOUNTED=()
SUDO=()

usage() {
    cat <<'EOF'
Usage: 00-bootloader.sh [--check] [--dry-run] [--removable]

Environment:
  FIX_BOOTLOADER=auto   auto (default): repair only if another OS is detected
                        true: always repair, false: never repair
  CHECK_ONLY=true       only report what would be done (same as --check)
  DRY_RUN=true          print commands without running them (same as --dry-run)
  GRUB_REMOVABLE=true   install to /EFI/BOOT/BOOTX64.EFI (same as --removable)
  ROOT_PART=/dev/...    root partition, needed when /mnt is not mounted
  EFI_PART=/dev/...     ESP, only needed when detection is ambiguous
EOF
}

has_root_entry() {
    local fstab="$1"
    [[ -f "$fstab" ]] || return 1
    awk '$1 !~ /^#/ && $2 == "/" { found = 1 } END { exit !found }' "$fstab"
}

resolve_disk() {
    lsblk -sno NAME,TYPE "$1" 2>/dev/null | awk '$2 == "disk" { print "/dev/" $1; exit }'
}

is_esp() {
    local dev="$1" pt fs
    pt="$(lsblk -rno PARTTYPE "$dev" 2>/dev/null | tr '[:upper:]' '[:lower:]')"
    fs="$(lsblk -rno FSTYPE "$dev" 2>/dev/null)"
    [[ "$pt" == "$ESP_GUID" && "$fs" == "vfat" ]]
}

list_esps() {
    lsblk -rno NAME,PARTTYPE,FSTYPE | awk -v g="$ESP_GUID" '
        tolower($2) == g && $3 == "vfat" { print "/dev/" $1 }
    '
}

# Picks the ESP for a given root disk. Prints the device on stdout.
select_esp() {
    local root_disk="$1" fstab_file="$2" explicit="${3:-}"
    local -a all=() same=()
    local e uuid fstab_esp=""

    if [[ -n "$explicit" ]]; then
        if ! is_esp "$explicit"; then
            echo "ERROR: EFI_PART=$explicit is not a vfat ESP." >&2
            return 1
        fi
        printf '%s\n' "$explicit"
        return 0
    fi

    mapfile -t all < <(list_esps)

    if (( ${#all[@]} == 0 )); then
        echo "ERROR: no EFI System Partition (vfat, type $ESP_GUID) found." >&2
        return 1
    fi

    for e in "${all[@]}"; do
        [[ "$(resolve_disk "$e")" == "$root_disk" ]] && same+=("$e")
    done

    if [[ -f "$fstab_file" ]]; then
        uuid="$(awk '$1 !~ /^#/ && ($2 == "/boot" || $2 == "/boot/efi" || $2 == "/efi") { print $1; exit }' "$fstab_file" | sed -n 's/^UUID=//p')"
        if [[ -n "$uuid" ]]; then
            fstab_esp="$(blkid -U "$uuid" 2>/dev/null || true)"
        fi
    fi

    if [[ -n "$fstab_esp" ]]; then
        printf '%s\n' "$fstab_esp"
        return 0
    fi

    if (( ${#same[@]} == 1 )); then
        printf '%s\n' "${same[0]}"
        return 0
    fi

    if (( ${#same[@]} > 1 )); then
        echo "ERROR: several ESPs on the same disk as root: ${same[*]}" >&2
        echo "Set EFI_PART=/dev/... explicitly." >&2
        return 1
    fi

    if (( ${#all[@]} == 1 )); then
        echo "WARN: using ${all[0]}, which is on a different disk than root." >&2
        printf '%s\n' "${all[0]}"
        return 0
    fi

    echo "ERROR: cannot choose an ESP. Candidates: ${all[*]}" >&2
    echo "Set EFI_PART=/dev/... explicitly." >&2
    return 1
}

# Prints the mountpoint the ESP has (or should have) inside the target.
detect_esp_mnt() {
    local fstab_file="$1" esp="$2" uuid mnt=""
    uuid="$(blkid -s UUID -o value "$esp" 2>/dev/null || true)"
    if [[ -n "$uuid" && -f "$fstab_file" ]]; then
        mnt="$(awk -v u="UUID=$uuid" '$1 == u { print $2; exit }' "$fstab_file")"
    fi
    if [[ -z "$mnt" && -f "$fstab_file" ]]; then
        mnt="$(awk '$1 !~ /^#/ && ($2 == "/boot" || $2 == "/boot/efi" || $2 == "/efi") { print $2; exit }' "$fstab_file")"
    fi
    printf '%s\n' "${mnt:-/boot/efi}"
}

detect_bootloader() {
    local root="$1"
    if [[ -f "${root}etc/default/grub" || -d "${root}boot/grub" ]]; then
        echo grub
    elif [[ -d "${root}boot/loader" || -f "${root}etc/kernel/install.conf" ]]; then
        echo systemd-boot
    else
        echo none
    fi
}

# Label of the first entry in BootOrder, classified from `efibootmgr -v` output.
# Prints: grub-first | other-first | no-grub-entry | unknown
boot_order_state() {
    local out="$1" order first label
    order="$(awk '/^BootOrder:/ { print $2; exit }' <<<"$out")"
    if [[ -z "$order" ]]; then
        echo unknown
        return 0
    fi
    first="${order%%,*}"
    label="$(awk -v n="Boot$first" '$1 == n || $1 == n "*" { $1 = ""; print; exit }' <<<"$out")"
    if ! grep -qE '^Boot[0-9A-Fa-f]{4}\*?[[:space:]]+GRUB' <<<"$out"; then
        echo no-grub-entry
    elif grep -qiE '^[[:space:]]*GRUB' <<<"$label"; then
        echo grub-first
    else
        echo other-first
    fi
}

# Fills OTHER_OS_STRONG (decisive signs of another OS) and OTHER_OS_WEAK
# (informational only, e.g. a data disk formatted as NTFS).
OTHER_OS_STRONG=()
OTHER_OS_WEAK=()
detect_other_os() {
    local esp_path="$1" efi_out="$2" found ntfs
    OTHER_OS_STRONG=()
    OTHER_OS_WEAK=()

    # 1. Firmware boot entries (works even if Windows has its own ESP/disk).
    found="$(grep -iE '^Boot[0-9A-Fa-f]{4}\*?[[:space:]]+(Windows Boot Manager|Microsoft)' <<<"$efi_out" | head -n1 || true)"
    if [[ -n "$found" ]]; then
        OTHER_OS_STRONG+=("UEFI entry: $(sed -E 's/^Boot[0-9A-Fa-f]{4}\*?[[:space:]]+//; s/[[:space:]]+(HD|PciRoot|BBS).*$//' <<<"$found")")
    fi

    # 2. Windows boot manager file on the ESP (the ESP may be root-only).
    if [[ -d "$esp_path/EFI" ]] || "${SUDO[@]}" test -d "$esp_path/EFI" 2>/dev/null; then
        found="$("${SUDO[@]}" find "$esp_path/EFI" -maxdepth 4 -ipath '*/microsoft/boot/bootmgfw.efi' -print -quit 2>/dev/null || true)"
        if [[ -n "$found" ]]; then
            OTHER_OS_STRONG+=("Windows boot manager on the ESP: ${found#"$esp_path"}")
        fi
    fi

    # 3. NTFS / BitLocker partitions: only a hint, they could be a data disk.
    ntfs="$(lsblk -rno NAME,FSTYPE 2>/dev/null | awk '$2 == "ntfs" || $2 == "BitLocker" { printf "/dev/%s ", $1 }' || true)"
    if [[ -n "$ntfs" ]]; then
        OTHER_OS_WEAK+=("NTFS/BitLocker partitions: ${ntfs% }")
    fi
}

main() {
    set -euo pipefail

    local FIX_BOOTLOADER="${FIX_BOOTLOADER:-auto}"
    local CHECK_ONLY="${CHECK_ONLY:-false}"
    local DRY_RUN="${DRY_RUN:-false}"
    local GRUB_REMOVABLE="${GRUB_REMOVABLE:-false}"
    local ROOT_PART="${ROOT_PART:-}"
    local EFI_PART="${EFI_PART:-}"

    local arg
    for arg in "$@"; do
        case "$arg" in
            --check) CHECK_ONLY=true ;;
            --dry-run) DRY_RUN=true ;;
            --removable) GRUB_REMOVABLE=true ;;
            -h|--help) usage; return 0 ;;
            *) echo "Unknown argument: $arg" >&2; usage >&2; return 2 ;;
        esac
    done

    case "$FIX_BOOTLOADER" in
        true|false|auto) ;;
        *) echo "ERROR: FIX_BOOTLOADER must be true, false or auto (got '$FIX_BOOTLOADER')." >&2; return 2 ;;
    esac

    if [[ "$CHECK_ONLY" != true && "$FIX_BOOTLOADER" == false ]]; then
        echo "FIX_BOOTLOADER=false; skipping the bootloader step."
        return 0
    fi

    if [[ ! -d /sys/firmware/efi ]]; then
        if [[ "$FIX_BOOTLOADER" == auto ]]; then
            echo "Not booted in UEFI mode; skipping the bootloader step."
            return 0
        fi
        echo "ERROR: this system is not booted in UEFI mode." >&2
        echo "This repair only supports UEFI. Check your firmware settings." >&2
        return 1
    fi

    SUDO=()
    (( EUID == 0 )) || SUDO=(sudo)

    MOUNTED=()
    cleanup() {
        local i
        for (( i=${#MOUNTED[@]}-1; i>=0; i-- )); do
            "${SUDO[@]}" umount "${MOUNTED[$i]}" 2>/dev/null || true
        done
    }
    trap cleanup EXIT

    run() {
        if [[ "$DRY_RUN" == true ]]; then
            printf '[dry-run]'
            printf ' %q' "$@"
            printf '\n'
        else
            "$@"
        fi
    }

    mount_tracked() {
        local src="$1" dst="$2"
        "${SUDO[@]}" mkdir -p "$dst"
        "${SUDO[@]}" mount "$src" "$dst"
        MOUNTED+=("$dst")
    }

    # --- context -----------------------------------------------------------

    local CTX TARGET root_src
    root_src="$(findmnt -no SOURCE / 2>/dev/null || true)"

    local live_root=false
    if [[ "$root_src" == *archiso* ]] || [[ "$(lsblk -no TYPE "$root_src" 2>/dev/null)" == loop ]]; then
        live_root=true
    fi

    if [[ "$live_root" == false ]] && has_root_entry /etc/fstab; then
        CTX=direct; TARGET=/
    elif has_root_entry /mnt/etc/fstab; then
        CTX=mnt; TARGET=/mnt
    elif [[ -n "$ROOT_PART" ]]; then
        CTX=manual; TARGET="$MNT_BASE"
    else
        CTX=none; TARGET=""
    fi

    if [[ "$CTX" == none ]]; then
        cat >&2 <<'EOF'
ERROR: could not find an installed system.

Run this script either:
  - inside the installed system (or its chroot), or
  - on the live ISO right after archinstall (/mnt mounted), or
  - on the live ISO with ROOT_PART=/dev/... set.

Example:
  ROOT_PART=/dev/nvme0n1p2 EFI_PART=/dev/nvme0n1p1 FIX_BOOTLOADER=true ./00-bootloader.sh
EOF
        return 1
    fi

    if [[ "$CTX" != direct ]] && ! command -v arch-chroot >/dev/null 2>&1; then
        echo "ERROR: arch-chroot not found (install arch-install-scripts)." >&2
        return 1
    fi

    if [[ "$CTX" == mnt ]] && ! findmnt -no SOURCE /mnt >/dev/null 2>&1; then
        echo "ERROR: /mnt is not mounted." >&2
        return 1
    fi

    if [[ "$CTX" == manual ]]; then
        if [[ ! -b "$ROOT_PART" ]]; then
            echo "ERROR: ROOT_PART=$ROOT_PART is not a block device." >&2
            return 1
        fi
        mount_tracked "$ROOT_PART" "$TARGET"
    fi

    target_path() {
        if [[ "$TARGET" == "/" ]]; then
            printf '%s' "$1"
        else
            printf '%s%s' "$TARGET" "$1"
        fi
    }

    in_target() {
        if [[ "$CTX" == direct ]]; then
            run "${SUDO[@]}" "$@"
        else
            run "${SUDO[@]}" arch-chroot "$TARGET" "$@"
        fi
    }

    # --- root --------------------------------------------------------------

    local ROOT_DEV=""
    case "$CTX" in
        direct) ROOT_DEV="$(findmnt -no SOURCE / 2>/dev/null || true)" ;;
        mnt)    ROOT_DEV="$(findmnt -no SOURCE /mnt 2>/dev/null || true)" ;;
        manual) ROOT_DEV="$ROOT_PART" ;;
    esac

    if [[ -z "$ROOT_DEV" ]]; then
        local uuid
        uuid="$(awk '$1 !~ /^#/ && $2 == "/" { print $1; exit }' "$(target_path /etc/fstab)" 2>/dev/null | sed -n 's/^UUID=//p')"
        if [[ -n "$uuid" ]]; then
            ROOT_DEV="$(blkid -U "$uuid" 2>/dev/null || true)"
        fi
    fi

    if [[ -z "$ROOT_DEV" ]]; then
        echo "ERROR: could not determine the root partition." >&2
        return 1
    fi

    if [[ "$(lsblk -no TYPE "$ROOT_DEV" 2>/dev/null)" == "loop" ]]; then
        echo "ERROR: root resolves to a loop device ($ROOT_DEV); refusing to touch the live ISO." >&2
        return 1
    fi

    local ROOT_DISK
    ROOT_DISK="$(resolve_disk "$ROOT_DEV")"

    # --- ESP ---------------------------------------------------------------

    local ESP_PART
    ESP_PART="$(select_esp "$ROOT_DISK" "$(target_path /etc/fstab)" "$EFI_PART")"

    if [[ "$ROOT_DEV" == "$ESP_PART" ]]; then
        echo "ERROR: root and ESP are the same device ($ROOT_DEV)." >&2
        return 1
    fi

    local live_bootmnt
    live_bootmnt="$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null || true)"
    if [[ -n "$live_bootmnt" && "$live_bootmnt" == "$ESP_PART" ]]; then
        echo "ERROR: $ESP_PART is the live USB's boot partition." >&2
        return 1
    fi

    # --- ESP mountpoint ----------------------------------------------------

    local ESP_MNT ESP_PATH
    ESP_MNT="$(detect_esp_mnt "$(target_path /etc/fstab)" "$ESP_PART")"
    ESP_PATH="$(target_path "$ESP_MNT")"

    local BOOTLOADER
    BOOTLOADER="$(detect_bootloader "$(target_path /)")"

    local ESP_IS_MOUNTED=false
    if [[ "$(findmnt -no SOURCE "$ESP_PATH" 2>/dev/null || true)" == "$ESP_PART" ]]; then
        ESP_IS_MOUNTED=true
    fi

    # --- inspect -----------------------------------------------------------

    # The ESP is needed to look for other operating systems, so mount it now
    # (it is unmounted again by the EXIT trap).
    if [[ "$ESP_IS_MOUNTED" == false ]]; then
        mount_tracked "$ESP_PART" "$ESP_PATH"
    fi

    local EFI_OUT ORDER_STATE GRUB_CFG_PATH
    EFI_OUT="$("${SUDO[@]}" efibootmgr -v 2>/dev/null || true)"
    ORDER_STATE="$(boot_order_state "$EFI_OUT")"
    GRUB_CFG_PATH="$(target_path /boot/grub/grub.cfg)"
    detect_other_os "$ESP_PATH" "$EFI_OUT"

    local CFG_HAS_OTHER=false
    if "${SUDO[@]}" grep -qi 'windows' "$GRUB_CFG_PATH" 2>/dev/null; then
        CFG_HAS_OTHER=true
    fi

    local VERDICT
    if [[ "$FIX_BOOTLOADER" == true ]]; then
        VERDICT="repair (forced by FIX_BOOTLOADER=true)"
    elif (( ${#OTHER_OS_STRONG[@]} == 0 )); then
        VERDICT="skip (no other OS detected)"
    elif [[ "$BOOTLOADER" == grub && "$ORDER_STATE" == grub-first && "$CFG_HAS_OTHER" == true ]]; then
        VERDICT="skip (GRUB is first and its menu already lists the other OS)"
    else
        VERDICT="repair (other OS detected)"
    fi

    # --- report ------------------------------------------------------------

    echo "Context:      $CTX"
    echo "Root:         $ROOT_DEV (disk $ROOT_DISK)"
    echo "ESP:          $ESP_PART (mountpoint $ESP_MNT)"
    echo "Bootloader:   $BOOTLOADER"
    echo "Boot order:   $ORDER_STATE"
    if (( ${#OTHER_OS_STRONG[@]} > 0 )); then
        local r
        for r in "${OTHER_OS_STRONG[@]}"; do echo "Other OS:     $r"; done
    else
        echo "Other OS:     none detected"
    fi
    if (( ${#OTHER_OS_WEAK[@]} > 0 )); then
        local r
        for r in "${OTHER_OS_WEAK[@]}"; do echo "Hint:         $r"; done
    fi
    echo "grub.cfg:     $([[ "$CFG_HAS_OTHER" == true ]] && echo 'lists another OS' || echo 'no other OS entry')"
    echo "Verdict:      $VERDICT"

    if [[ "$CHECK_ONLY" == true ]]; then
        echo
        echo "Check only; nothing was changed."
        return 0
    fi

    if [[ "$VERDICT" == skip* ]]; then
        return 0
    fi

    if [[ "$BOOTLOADER" == systemd-boot ]]; then
        echo "ERROR: systemd-boot detected. This script only repairs GRUB." >&2
        echo "Refusing to replace an existing systemd-boot setup." >&2
        return 1
    fi

    # --- repair ------------------------------------------------------------

    prioritize_grub() {
        local out num order new_order p
        local -a parts=()

        out="$(efibootmgr -v 2>/dev/null)" || {
            echo "WARN: efibootmgr failed; set the boot order in your firmware." >&2
            return 0
        }

        num="$(awk '/^Boot[0-9A-Fa-f]{4}\*?[[:space:]]+GRUB/ {
            s = $1; sub(/^Boot/, "", s); sub(/\*.*/, "", s); print s; exit
        }' <<<"$out")"

        if [[ -z "$num" ]]; then
            echo "WARN: no GRUB entry in UEFI NVRAM." >&2
            echo "      Pick it manually in the firmware boot menu, or retry with GRUB_REMOVABLE=true." >&2
            return 0
        fi

        order="$(awk '/^BootOrder:/ { print $2; exit }' <<<"$out")"
        new_order="$num"
        IFS=',' read -ra parts <<<"$order"
        for p in "${parts[@]}"; do
            [[ -z "$p" || "$p" == "$num" ]] && continue
            new_order+=",$p"
        done

        if [[ "$order" == "$new_order" ]]; then
            echo "GRUB is already first in BootOrder."
            return 0
        fi

        run "${SUDO[@]}" efibootmgr -o "$new_order"
    }

    echo
    echo "==> Installing bootloader packages"
    in_target pacman -S --needed --noconfirm grub efibootmgr os-prober ntfs-3g

    local GRUB_TARGET="x86_64-efi"
    [[ "$(uname -m)" == "aarch64" ]] && GRUB_TARGET="arm64-efi"

    local -a grub_args=(--target="$GRUB_TARGET" --efi-directory="$ESP_MNT" --bootloader-id=GRUB --recheck)
    if [[ "$GRUB_REMOVABLE" == true ]]; then
        grub_args+=(--removable --no-nvram)
    fi

    echo "==> Installing GRUB to $ESP_PART"
    in_target grub-install "${grub_args[@]}"

    echo "==> Enabling os-prober"
    local GRUB_DEFAULT
    GRUB_DEFAULT="$(target_path /etc/default/grub)"
    if [[ ! -f "$GRUB_DEFAULT" ]]; then
        run "${SUDO[@]}" mkdir -p "$(dirname "$GRUB_DEFAULT")"
        run "${SUDO[@]}" touch "$GRUB_DEFAULT"
    fi
    if [[ ! -f "$GRUB_DEFAULT.bak" ]]; then
        run "${SUDO[@]}" cp -a "$GRUB_DEFAULT" "$GRUB_DEFAULT.bak"
    fi
    if grep -qE '^[[:space:]]*#?[[:space:]]*GRUB_DISABLE_OS_PROBER=' "$GRUB_DEFAULT"; then
        run "${SUDO[@]}" sed -i -E \
            's|^[[:space:]]*#?[[:space:]]*GRUB_DISABLE_OS_PROBER=.*|GRUB_DISABLE_OS_PROBER=false|' \
            "$GRUB_DEFAULT"
    elif [[ "$DRY_RUN" == true ]]; then
        echo "[dry-run] append GRUB_DISABLE_OS_PROBER=false to $GRUB_DEFAULT"
    else
        printf '\nGRUB_DISABLE_OS_PROBER=false\n' | "${SUDO[@]}" tee -a "$GRUB_DEFAULT" >/dev/null
    fi

    echo "==> Regenerating grub.cfg"
    in_target grub-mkconfig -o /boot/grub/grub.cfg

    if [[ "$DRY_RUN" != true ]]; then
        local GRUB_CFG
        GRUB_CFG="$(target_path /boot/grub/grub.cfg)"
        if [[ ! -s "$GRUB_CFG" ]] || ! grep -q '^menuentry' "$GRUB_CFG"; then
            echo "ERROR: $GRUB_CFG is missing or has no menuentry." >&2
            return 1
        fi
    fi

    echo "==> Putting GRUB first in the UEFI boot order"
    prioritize_grub

    if [[ "$DRY_RUN" != true ]]; then
        echo "==> Verifying"
        local state after_efi
        after_efi="$("${SUDO[@]}" efibootmgr -v 2>/dev/null || true)"
        state="$(boot_order_state "$after_efi")"
        if [[ "$GRUB_REMOVABLE" != true && "$state" != grub-first ]]; then
            echo "WARN: GRUB is not first in BootOrder (state: $state)." >&2
            echo "      The firmware may be overriding it. Retry with GRUB_REMOVABLE=true," >&2
            echo "      or move GRUB up in the firmware boot menu." >&2
        fi
        if (( ${#OTHER_OS_STRONG[@]} > 0 )) && ! "${SUDO[@]}" grep -qi 'windows' "$GRUB_CFG_PATH" 2>/dev/null; then
            echo "WARN: the other OS was detected but grub.cfg has no entry for it." >&2
            echo "      Disable Windows Fast Startup/hibernation, boot Windows once," >&2
            echo "      shut it down fully and rerun. Details: README, os-prober section." >&2
        fi
    fi

    echo
    echo "Bootloader repair complete."
    echo "Reboot and check the firmware boot menu if Arch still does not start."
}

# Run when executed as a file, via `bash -c "$(curl ...)"` or `curl | bash -s`
# (BASH_SOURCE is empty in the last two); do nothing when sourced.
if [[ -z "${BASH_SOURCE[0]:-}" || "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # Subshell so main's `set -e` does not leak and the exit code is catchable.
    ( main "$@" )
    rc=$?
    if (( rc != 0 )) && [[ "${FIX_BOOTLOADER:-auto}" == auto ]]; then
        echo "WARN: bootloader step failed (exit $rc); continuing because FIX_BOOTLOADER=auto." >&2
        echo "      Run it again with --check to see what was detected." >&2
        exit 0
    fi
    exit "$rc"
fi
