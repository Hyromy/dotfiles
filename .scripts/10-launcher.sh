#!/usr/bin/env bash

set -euo pipefail

# Hides launcher entries without uninstalling anything: copies the system
# .desktop file to ~/.local/share/applications and sets NoDisplay=true, which
# keeps MIME associations and the app itself working.
# Missing files (package not installed or already removed) are skipped.

[[ "${DO_LAUNCHER:-true}" == "true" ]] || exit 0

HIDE=(
    xfce4-about.desktop            # About Xfce (libxfce4ui, needed by thunar)
    nm-connection-editor.desktop   # Advanced Network Configuration
    thunar-bulk-rename.desktop     # still available from inside Thunar
    thunar.desktop
    thunar-settings.desktop
    thunar-volman-settings.desktop
    cmake-gui.desktop              # cmake is a build dependency
    org.fontforge.FontForge.desktop
    fontforge.desktop              # older packaging name
    qv4l2.desktop                  # Qt V4L2 test utility (v4l-utils)
    qvidcap.desktop                # Qt V4L2 video capture utility (v4l-utils)
    uuctl.desktop                  # uwsm unit control
    btop.desktop
    lstopo.desktop                 # Hardware Locality (hwloc, needed by onetbb/openmpi)
    assistant.desktop              # Qt Assistant (qt6-tools, needed by freecad)
    designer.desktop               # Qt Designer
    linguist.desktop               # Qt Linguist
    qdbusviewer.desktop            # Qt D-Bus Viewer
    kitty.desktop
    micro.desktop
    com.saivert.pwvucontrol.desktop
    zen.desktop

    # Apps 09-clean.sh removes when possible; hidden if they had to stay.
    htop.desktop
    org.kde.dolphin.desktop
    firefox.desktop
    equibop.desktop
)

if [[ -n "${APP_DIRS:-}" ]]; then
    read -ra SYSTEM_DIRS <<<"$APP_DIRS"
else
    SYSTEM_DIRS=(/usr/share/applications /usr/local/share/applications)
fi
USER_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$USER_DIR"

for id in "${HIDE[@]}"; do
    src=""
    for dir in "${SYSTEM_DIRS[@]}"; do
        if [[ -f "$dir/$id" ]]; then
            src="$dir/$id"
            break
        fi
    done

    if [[ -z "$src" ]]; then
        echo "Skipping $id (not installed)"
        continue
    fi

    dest="$USER_DIR/$id"
    cp -f "$src" "$dest"
    sed -i '/^NoDisplay=/d' "$dest"
    sed -i '0,/^\[Desktop Entry\]/s//[Desktop Entry]\nNoDisplay=true/' "$dest"
    echo "Hidden $id"
done

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$USER_DIR" || true
fi
