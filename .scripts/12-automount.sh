#!/usr/bin/env bash

set -euo pipefail

# Auto-mount USB drives in Thunar. Packages (thunar, thunar-volman, gvfs, udisks2,
# exfatprogs, dosfstools) come from .packages/pacman.txt, and the Thunar daemon
# is started from hypr-user.lua. This only turns the volume-management options on;
# they live in xfconf (channel thunar-volman), not in a plain config file.

[[ "${DO_AUTOMOUNT:-true}" == "true" ]] || exit 0

if ! command -v xfconf-query >/dev/null 2>&1; then
    echo "WARN: xfconf-query not found (xfconf is a dependency of thunar); skipping." >&2
    exit 0
fi

# Outside a graphical session there is no D-Bus session bus; start a private one
# just for these writes (xfconfd saves them to ~/.config/xfce4/xfconf/).
xq() {
    if [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
        xfconf-query "$@"
    else
        dbus-run-session -- xfconf-query "$@"
    fi
}

for prop in /automount-drives/enabled /automount-media/enabled; do
    # -n -t bool creates the property when it does not exist yet.
    if xq -c thunar-volman -p "$prop" -n -t bool -s true; then
        echo "thunar-volman $prop = true"
    else
        echo "WARN: could not set $prop; enable it in Thunar > Edit > Preferences > Advanced." >&2
    fi
done
