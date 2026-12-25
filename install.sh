#!/bin/bash
# Usage: ./install.sh [--uninstall]
# Override a shortcut: AREA_KEY='Meta+F4' ./install.sh   (several: 'Meta+F4, F9')
# Leave out the Windows-style keys: WINDOWS_KEYS=no ./install.sh
# Leave out the search window: SPOTLIGHT=no ./install.sh
# Leave out the Dock: DOCK=no ./install.sh
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
bin="$HOME/.local/bin/macish"
search="$HOME/.local/bin/spotlight"
dock="$HOME/.local/bin/dock"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
apps="$data/applications"
parts="$data/macish"
config="${XDG_CONFIG_HOME:-$HOME/.config}"
login="$config/autostart/macish-spotlight.desktop"
dock_login="$config/autostart/macish-dock.desktop"
dock_pages=(dock.qml dock-stack.qml dock-settings.qml)
serials="${XDG_STATE_HOME:-$HOME/.local/state}/kglobalshortcutsstaterc"
service=plasma-kglobalaccel.service
wayland=; if [ "${XDG_SESSION_TYPE:-}" = wayland ]; then wayland=1; fi

# Meta is the Windows key, or Command on a Mac keyboard.
# KDE sees Shift+3, 4 and 5 as "#", "$" and "%" (US layout),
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
search_entry="macish-spotlight|Spotlight search|\"$search\"|${SPOTLIGHT_KEY:-Meta+Space, Alt+Space}"
dock_entry="macish-dock|Turn Dock hiding on or off|\"$dock\" --toggle-hiding|${DOCK_KEY:-Meta+Alt+D}"
# Until December 2026 this tool was called area-screenshot.
old=area-screenshot
old_entry="$old-spotlight|||"
uninstall=; if [ "${1:-}" = --uninstall ]; then uninstall=1; fi

for c in kwriteconfig6 kbuildsycoca6 systemctl busctl; do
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
    if [ "${DOCK:-yes}" != no ] && [ -z "$wayland" ]; then
        echo "Leaving out the Dock: it needs Wayland, with Plasma 6.8 or newer." >&2
        DOCK=no
    elif [ "${DOCK:-yes}" != no ] && ! /usr/bin/python3 - 2>/dev/null <<'EOF'
import ctypes, os
import PySide6.QtDBus, PySide6.QtQml, PySide6.QtQuick
from PySide6.QtCore import QLibraryInfo
modules = QLibraryInfo.path(QLibraryInfo.LibraryPath.QmlImportsPath) + "/org/kde/"
assert os.path.exists(modules + "taskmanager") and os.path.exists(modules + "kirigami")
ctypes.CDLL("libLayerShellQtInterface.so.6")
EOF
    then
        echo "Leaving out the Dock: it needs Plasma's task manager and PySide6's Qt Quick. See INSTALL.md." >&2
        DOCK=no
    fi
    command -v ffmpeg >/dev/null || echo "Install ffmpeg too if you want to record the screen." >&2
    if [ "$wayland" ]; then
        version=$(kwin_wayland --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1 || true)
        if [ "$(printf '%s\n' 6.8 "${version:-0}" | sort -V | head -1)" != 6.8 ]; then
            echo "On Wayland this tool needs Plasma 6.8 or newer. On older versions, log in with Plasma (X11)." >&2
            exit 1
        fi
        command -v wl-copy >/dev/null || echo "Install wl-clipboard too: copying pictures needs it." >&2
        gst-inspect-1.0 --exists pipewiresrc 2>/dev/null ||
            echo "Install gst-plugin-pipewire too if you want to record the screen." >&2
    fi
fi

add=() remove=("$old_entry") drop_search= drop_dock=
if [ "$uninstall" ]; then remove+=("${entries[@]}"); else add+=("${entries[@]}"); fi
if [ "$uninstall" ] || [ "${SPOTLIGHT:-yes}" = no ]; then
    remove+=("$search_entry") drop_search=1
else
    add+=("$search_entry")
fi
if [ "$uninstall" ] || [ "${DOCK:-yes}" = no ]; then
    remove+=("$dock_entry") drop_dock=1
else
    add+=("$dock_entry")
fi

# Spotlight and the Dock stay in memory; stop the old copies before replacing them.
if [ -x "$search" ]; then "$search" --quit || true; fi
busctl --user call macish.dock /dock macish.dock quit >/dev/null 2>&1 || true
if [ "$uninstall" ]; then rm -f -- "$bin" "$parts/kwin.py"; fi
if [ "$drop_search" ]; then
    rm -f -- "$search" "$parts/spotlight.qml" "$login"
fi
if [ "$drop_dock" ]; then rm -f -- "$dock" "${dock_pages[@]/#/$parts/}" "$dock_login"; fi
rmdir -- "$parts" 2>/dev/null || true
rm -f -- "$HOME/.local/bin/$old" "$data/$old/kwin.py" "$data/$old/spotlight.qml" "$config/autostart/$old-spotlight.desktop"
rmdir -- "$data/$old" 2>/dev/null || true
if [ -z "$uninstall" ] && [ -e "$config/$old/$old.conf" ] && [ ! -e "$config/macish/macish.conf" ]; then
    mkdir -p "$config/macish"
    mv -- "$config/$old/$old.conf" "$config/macish/macish.conf"
    rmdir -- "$config/$old" 2>/dev/null || true
fi

# On Wayland, KWin itself handles the shortcuts, and it can't be stopped to edit its file.
kwin_keys() {
    busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel "$@" 2>/dev/null
}
if [ "$wayland" ]; then
    for e in "${remove[@]}"; do kwin_keys unregister ss "${e%%|*}.desktop" _launch >/dev/null || true; done
fi

desktop_file() {    # name, command, icon
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\nIcon=%s\nNoDisplay=true\nStartupNotify=false\n' "$@"
}
for e in "${remove[@]}"; do rm -f -- "$apps/${e%%|*}.desktop"; done
if [ "${#add[@]}" -gt 0 ]; then
    mkdir -p "${bin%/*}" "$apps" "$parts" "${serials%/*}"
    install -m755 macish "$bin"
    install -m644 kwin.py "$parts/kwin.py"
fi
for e in "${add[@]}"; do
    IFS='|' read -r file name cmd _ <<< "$e"
    icon=camera-photo
    if [ "$e" = "$search_entry" ]; then
        icon=search
        mkdir -p "${login%/*}"
        install -m755 spotlight "$search"
        install -m644 spotlight.qml "$parts/spotlight.qml"
        { desktop_file "$name" "$cmd --background" "$icon"; echo 'OnlyShowIn=KDE;'; } > "$login"
    elif [ "$e" = "$dock_entry" ]; then
        icon=user-desktop
        mkdir -p "${dock_login%/*}"
        install -m755 dock "$dock"
        install -m644 "${dock_pages[@]}" "$parts/"
        { desktop_file Dock "\"$dock\"" "$icon"; echo 'OnlyShowIn=KDE;'; } > "$dock_login"
    fi
    desktop_file "$name" "$cmd" "$icon" > "$apps/$file.desktop"
done
kbuildsycoca6 >/dev/null 2>&1 || true

if [ "$wayland" ]; then
    # Hand the keys to the running KWin. It saves them half a second later.
    for e in "${add[@]}"; do
        IFS='|' read -r file name _ key <<< "$e"
        # Each key travels as four numbers, for sequences of up to four presses.
        numbers=$(/usr/bin/python3 -c '
import sys
from PySide6.QtGui import QKeySequence
keys = [QKeySequence(k.strip())[0].toCombined() for k in sys.argv[1].split(", ")]
print(len(keys), *(f"4 {k} 0 0 0" for k in keys))' "$key")
        for _ in 1 2 3 4 5 6 7 8; do        # KWin needs a moment to notice the new .desktop files
            kwin_keys doRegister as 4 "$file.desktop" _launch "$name" "$name" || true
            # 6: replace the old keys, and start listening. It answers with the keys now in use.
            # shellcheck disable=SC2086
            got=$(kwin_keys setShortcutKeys 'asa(ai)u' 4 "$file.desktop" _launch "$name" "$name" $numbers 6) || true
            if [[ $got == "a(ai) "[1-9]* ]]; then break; fi
            sleep .5
        done
    done
    sleep 1.5
elif systemctl --user show-environment >/dev/null 2>&1; then
    # The shortcut service rewrites its config on exit, so edit it while stopped.
    trap 'systemctl --user start "$service"' EXIT
    systemctl --user stop "$service"
fi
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
if [ -x "$search" ] && [ "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]; then
    setsid -f "$search" --background >/dev/null 2>&1 < /dev/null
fi
if [ -x "$dock" ] && [ "${WAYLAND_DISPLAY:-}" ]; then setsid -f "$dock" >/dev/null 2>&1 < /dev/null; fi
echo "Installed."
if [ "$win_area" ] && command -v spectacle >/dev/null; then
    echo "Print, Meta+Print, Meta+Shift+S and Meta+Shift+R now open this tool instead of Spectacle."
    echo "To give them back: WINDOWS_KEYS=no ./install.sh"
fi
if [ -x "$search" ] && [ -z "${SPOTLIGHT_KEY:-}" ]; then
    echo "Alt+Space now opens Spotlight instead of KRunner, which stays on Alt+F2."
fi
if [ "$wayland" ]; then
    echo "Keys that belonged to another program change over the next time you log in."
fi
