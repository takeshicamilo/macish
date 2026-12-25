#!/bin/bash
# Usage: ./install.sh [--uninstall]
# Override a shortcut: AREA_KEY='Meta+F4' ./install.sh   (several: 'Meta+F4, F9')
# Leave out the Windows-style keys: WINDOWS_KEYS=no ./install.sh
# Leave out the search window: SPOTLIGHT=no ./install.sh
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
bin="$HOME/.local/bin/area-screenshot"
search="$HOME/.local/bin/spotlight"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
apps="$data/applications"
page="$data/area-screenshot/spotlight.qml"
login="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/area-screenshot-spotlight.desktop"
serials="${XDG_STATE_HOME:-$HOME/.local/state}/kglobalshortcutsstaterc"
service=plasma-kglobalaccel.service

# Meta is the Windows key, or Command on a Mac keyboard.
# KDE on X11 sees Shift+3, 4 and 5 as "#", "$" and "%" (US layout),
# so Meta+Shift+4 is stored as Meta+$
win_area=', Meta+Shift+S, Print'
win_full=', Meta+Print'
win_bar=', Meta+Shift+R'
if [ "${WINDOWS_KEYS:-yes}" = no ]; then win_area=; win_full=; win_bar=; fi
# file | name | program and arguments | shortcut
entries=(
    "screenshot-area-desktop|Screenshot area to Desktop|\"$bin\"|${AREA_KEY:-Meta+\$}"
    "screenshot-area-clipboard|Screenshot area to clipboard|\"$bin\" --clipboard|${AREA_CLIP_KEY:-Meta+Ctrl+\$$win_area}"
    "screenshot-full-desktop|Screenshot screen to Desktop|\"$bin\" --full|${FULL_KEY:-Meta+#$win_full}"
    "screenshot-full-clipboard|Screenshot screen to clipboard|\"$bin\" --full --clipboard|${FULL_CLIP_KEY:-Meta+Ctrl+#}"
    "screenshot-toolbar|Screenshot and recording toolbar|\"$bin\" --toolbar|${TOOLBAR_KEY:-Meta+%$win_bar}"
)
search_entry="area-screenshot-spotlight|Spotlight search|\"$search\"|${SPOTLIGHT_KEY:-Meta+Space, Alt+Space}"
uninstall=; if [ "${1:-}" = --uninstall ]; then uninstall=1; fi

for c in kwriteconfig6 kbuildsycoca6 systemctl; do
    command -v "$c" >/dev/null || { echo "Missing $c: this installer needs KDE Plasma 6." >&2; exit 1; }
done

if [ -z "$uninstall" ]; then
    /usr/bin/python3 -c 'import PySide6.QtWidgets' 2>/dev/null ||
        { echo "Missing PySide6. See INSTALL.md for the packages." >&2; exit 1; }
    if [ "${SPOTLIGHT:-yes}" != no ] && ! /usr/bin/python3 - 2>/dev/null <<'EOF'
import os
import PySide6.QtDBus, PySide6.QtQml, PySide6.QtQuick
from PySide6.QtCore import QLibraryInfo
modules = QLibraryInfo.path(QLibraryInfo.LibraryPath.QmlImportsPath) + "/org/kde/"
assert os.path.exists(modules + "milou") and os.path.exists(modules + "kirigami")
EOF
    then
        echo "Leaving out Spotlight: it needs Milou and PySide6's Qt Quick. See INSTALL.md." >&2
        SPOTLIGHT=no
    fi
    command -v ffmpeg >/dev/null || echo "Install ffmpeg too if you want to record the screen." >&2
fi

add=() remove=()
if [ "$uninstall" ]; then
    remove=("${entries[@]}" "$search_entry")
elif [ "${SPOTLIGHT:-yes}" = no ]; then
    add=("${entries[@]}") remove=("$search_entry")
else
    add=("${entries[@]}" "$search_entry")
fi

# Spotlight stays in memory; stop the old copy before replacing it.
if [ -x "$search" ]; then "$search" --quit || true; fi
if [ "$uninstall" ]; then rm -f -- "$bin"; fi
if [ "${#remove[@]}" -gt 0 ]; then
    rm -f -- "$search" "$page" "$login"
    rmdir -- "${page%/*}" 2>/dev/null || true
fi

desktop_file() {    # name, command, icon
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\nIcon=%s\nNoDisplay=true\nStartupNotify=false\n' "$@"
}
for e in "${remove[@]}"; do rm -f -- "$apps/${e%%|*}.desktop"; done
if [ "${#add[@]}" -gt 0 ]; then
    mkdir -p "${bin%/*}" "$apps" "${serials%/*}"
    install -m755 area-screenshot "$bin"
fi
for e in "${add[@]}"; do
    IFS='|' read -r file name cmd _ <<< "$e"
    icon=camera-photo
    if [ "$e" = "$search_entry" ]; then
        icon=search
        mkdir -p "${page%/*}" "${login%/*}"
        install -m755 spotlight "$search"
        install -m644 spotlight.qml "$page"
        { desktop_file "$name" "$cmd --background" "$icon"; echo 'OnlyShowIn=KDE;'; } > "$login"
    fi
    desktop_file "$name" "$cmd" "$icon" > "$apps/$file.desktop"
done
kbuildsycoca6 >/dev/null 2>&1 || true

# The shortcut service rewrites its config on exit, so edit it while stopped.
trap 'systemctl --user start "$service"' EXIT
systemctl --user stop "$service"
# When two shortcuts want the same key, KDE gives it to the one with the lowest
# serial number. With 1, ours win over KRunner and Spectacle, whose own settings
# stay as they are and count again after uninstalling.
save_key() {    # name, then the keys or --delete
    local serial=1; if [ "$2" = --delete ]; then serial=--delete; fi
    kwriteconfig6 --file kglobalshortcutsrc --group services --group "$1.desktop" --key _launch "$2"
    kwriteconfig6 --file "$serials" --group services --group "$1.desktop" --key _launch "$serial"
}
for e in "${remove[@]}"; do save_key "${e%%|*}" --delete; done
for e in "${add[@]}"; do
    IFS='|' read -r file name _ key <<< "$e"
    save_key "$file" "${key//, /$'\t'}"
    echo "$name:  $key"
done
if [ "$uninstall" ]; then
    echo "Uninstalled."
    exit
fi
if [ -x "$search" ] && [ "${DISPLAY:-}" ]; then
    setsid -f "$search" --background >/dev/null 2>&1 < /dev/null
fi
echo "Installed."
if [ "$win_area" ] && command -v spectacle >/dev/null; then
    echo "Print, Meta+Print, Meta+Shift+S and Meta+Shift+R now open this tool instead of Spectacle."
    echo "To give them back: WINDOWS_KEYS=no ./install.sh"
fi
if [ -x "$search" ] && [ -z "${SPOTLIGHT_KEY:-}" ]; then
    echo "Alt+Space now opens Spotlight instead of KRunner, which stays on Alt+F2."
fi
if [ "${XDG_SESSION_TYPE:-x11}" = wayland ]; then
    echo "You are on Wayland, where this tool doesn't work. Log out and pick Plasma (X11)." >&2
fi
