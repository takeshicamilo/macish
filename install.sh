#!/bin/bash
# Usage: ./install.sh [--uninstall]
# Override a shortcut: AREA_KEY='Meta+F4' ./install.sh   (several: 'Meta+F4, F9')
# Leave out the Windows-style keys: WINDOWS_KEYS=no ./install.sh
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
bin="$HOME/.local/bin/area-screenshot"
apps="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
service=plasma-kglobalaccel.service

# Meta is the Windows key, or Command on a Mac keyboard.
# KDE on X11 sees Shift+3 as "#" and Shift+4 as "$" (US layout),
# so Meta+Shift+4 is stored as Meta+$
win_area=', Meta+Shift+S, Print'
win_full=', Meta+Print'
if [ "${WINDOWS_KEYS:-yes}" = no ]; then win_area=; win_full=; fi
# file | name | arguments | shortcut
entries=(
    "screenshot-area-desktop|Screenshot area to Desktop||${AREA_KEY:-Meta+\$}"
    "screenshot-area-clipboard|Screenshot area to clipboard| --clipboard|${AREA_CLIP_KEY:-Meta+Ctrl+\$$win_area}"
    "screenshot-full-desktop|Screenshot screen to Desktop| --full|${FULL_KEY:-Meta+#$win_full}"
    "screenshot-full-clipboard|Screenshot screen to clipboard| --full --clipboard|${FULL_CLIP_KEY:-Meta+Ctrl+#}"
)
uninstall=; [ "${1:-}" = --uninstall ] && uninstall=1

for c in kwriteconfig6 kbuildsycoca6 systemctl; do
    command -v "$c" >/dev/null || { echo "Missing $c: this installer needs KDE Plasma 6." >&2; exit 1; }
done

if [ "$uninstall" ]; then
    rm -f -- "$bin"
else
    /usr/bin/python3 -c 'import PySide6.QtWidgets' 2>/dev/null ||
        { echo "Missing PySide6 (Arch: pyside6, Fedora: python3-pyside6)." >&2; exit 1; }
    mkdir -p "$HOME/.local/bin" "$apps"
    install -m755 area-screenshot "$bin"
fi
for e in "${entries[@]}"; do
    IFS='|' read -r file name args _ <<< "$e"
    if [ "$uninstall" ]; then
        rm -f -- "$apps/$file.desktop"
    else
        printf '[Desktop Entry]\nType=Application\nName=%s\nExec="%s"%s\nIcon=camera-photo\nNoDisplay=true\nStartupNotify=false\n' \
            "$name" "$bin" "${args:+ ${args# }}" > "$apps/$file.desktop"
    fi
done
kbuildsycoca6 >/dev/null 2>&1 || true

# The shortcut service rewrites its config on exit, so edit it while stopped.
trap 'systemctl --user start "$service"' EXIT
systemctl --user stop "$service"
for e in "${entries[@]}"; do
    IFS='|' read -r file name _ key <<< "$e"
    if [ "$uninstall" ]; then set -- --delete; else set -- "${key//, /$'\t'}"; echo "$name:  $key"; fi
    kwriteconfig6 --file kglobalshortcutsrc --group services --group "$file.desktop" --key _launch "$@"
done
if [ "$uninstall" ]; then
    echo "Uninstalled."
else
    echo "Installed."
    if [ "$win_area" ] && command -v spectacle >/dev/null; then
        echo "Print, Meta+Print and Meta+Shift+S now open this tool instead of Spectacle."
        echo "To give them back: WINDOWS_KEYS=no ./install.sh"
    fi
fi
