#!/bin/bash
# macOS-style keyboard shortcuts through keyd.
# Usage: ./mac-keys/install.sh [--uninstall]
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
app="$HOME/.config/keyd/app.conf"           # the path keyd-application-mapper reads
autostart="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/keyd-application-mapper.desktop"
mark='\(macish\|area-screenshot\) mac-keys'      # the second is this tool's old name
die() { echo "$*" >&2; exit 1; }
as_root() { if [ -t 0 ]; then sudo "$@"; else pkexec "$@"; fi; }

command -v keyd >/dev/null ||
    die "Missing keyd (Arch: sudo pacman -S keyd, others: https://github.com/rvaiya/keyd)."

if [ "${1:-}" = --uninstall ]; then
    pkill -u "$(id -u)" -f keyd-application-mapper || true
    sg keyd -c 'keyd bind reset' >/dev/null 2>&1 || true
    if grep -qs "$mark" "$app"; then
        # Earlier rules of your own still need the helper at login.
        if [ -e "$app.before-mac-keys" ]; then mv -- "$app.before-mac-keys" "$app"
        else rm -f -- "$app" "$autostart"; fi
    fi
    as_root /bin/sh -c '
        set -e
        conf=/etc/keyd/default.conf
        if grep -qs "$1" "$conf"; then
            rm -f -- "$conf"
            [ ! -e "$conf.before-mac-keys" ] || mv -- "$conf.before-mac-keys" "$conf"
        fi
        systemctl restart keyd' sh "$mark"
    echo "Uninstalled. keyd itself is still installed."
    exit
fi

/usr/bin/python3 -c 'import dbus, gi' 2>/dev/null ||
    die "Missing Python D-Bus modules (Arch: sudo pacman -S python-dbus python-gobject).
Without them, Cmd+C in a terminal would interrupt programs instead of copying."
keyd check keyd.conf >/dev/null || die "This version of keyd doesn't accept keyd.conf; keyd 2.5 or newer is needed."

# An existing configuration is kept next to the new one and restored by --uninstall.
as_root /bin/sh -c '
    set -e
    conf=/etc/keyd/default.conf
    mkdir -p /etc/keyd
    if [ -e "$conf" ] && ! grep -q "$3" "$conf"; then cp -p -- "$conf" "$conf.before-mac-keys"; fi
    install -m644 "$1" "$conf"
    groupadd -f keyd
    usermod -aG keyd "$2"
    systemctl enable keyd
    systemctl restart keyd' sh "$PWD/keyd.conf" "$(id -un)" "$mark"

mkdir -p "$(dirname "$app")" "$(dirname "$autostart")"
if [ -e "$app" ] && ! grep -q "$mark" "$app"; then cp -p -- "$app" "$app.before-mac-keys"; fi
install -m644 app.conf "$app"
# sg: works right away, without logging in again to join the keyd group
cat > "$autostart" <<'EOF'
[Desktop Entry]
Type=Application
Name=keyd application mapper
Exec=sg keyd -c keyd-application-mapper
X-KDE-autostart-phase=2
EOF
pkill -u "$(id -u)" -f keyd-application-mapper || true
setsid sg keyd -c keyd-application-mapper >/dev/null 2>&1 < /dev/null &

echo "Installed. If the keyboard ever misbehaves, press Backspace+Escape+Enter to stop keyd."
