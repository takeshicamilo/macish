#!/bin/bash
# Usage: ./install.sh [--uninstall]
# Override the shortcuts: SAVE_KEY='Meta+$' CLIP_KEY='Meta+Ctrl+$' ./install.sh
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
# KDE on X11 sees Shift+4 as "$" (US layout), so Meta+Shift+4 is stored as Meta+$
SAVE_KEY=${SAVE_KEY:-'Meta+$'}
CLIP_KEY=${CLIP_KEY:-'Meta+Ctrl+$'}
bin="$HOME/.local/bin/area-screenshot"
apps="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
save=screenshot-area-desktop.desktop
clip=screenshot-area-clipboard.desktop
service=plasma-kglobalaccel.service

for c in kwriteconfig6 kbuildsycoca6 systemctl; do
    command -v "$c" >/dev/null || { echo "Missing $c: this installer needs KDE Plasma 6." >&2; exit 1; }
done

entry() { # file, name, arguments
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec="%s"%s\nIcon=camera-photo\nNoDisplay=true\nStartupNotify=false\n' \
        "$2" "$bin" "$3" > "$apps/$1"
}
bind() { kwriteconfig6 --file kglobalshortcutsrc --group services --group "$1" --key _launch "${@:2}"; }

if [ "${1:-}" = --uninstall ]; then
    rm -f -- "$bin" "$apps/$save" "$apps/$clip"
else
    /usr/bin/python3 -c 'import PySide6.QtWidgets' 2>/dev/null ||
        { echo "Missing PySide6 (Arch: pyside6, Fedora: python3-pyside6)." >&2; exit 1; }
    mkdir -p "$HOME/.local/bin" "$apps"
    install -m755 area-screenshot "$bin"
    entry "$save" "Screenshot area to Desktop" ""
    entry "$clip" "Screenshot area to clipboard" " --clipboard"
fi

kbuildsycoca6 >/dev/null 2>&1 || true
# The shortcut service rewrites its config on exit, so edit it while stopped.
trap 'systemctl --user start "$service"' EXIT
systemctl --user stop "$service"
if [ "${1:-}" = --uninstall ]; then
    bind "$save" --delete; bind "$clip" --delete
    echo "Uninstalled."
else
    bind "$save" "$SAVE_KEY"; bind "$clip" "$CLIP_KEY"
    echo "Installed. Save to Desktop: $SAVE_KEY   Copy to clipboard: $CLIP_KEY"
fi
