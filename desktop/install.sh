#!/bin/sh
# Builds the widget on this Linux machine, installs it and starts it at login.
#
#   ./install.sh USER@HOST     install, update or change the server
#   ./install.sh --uninstall   remove everything this script added
set -eu
cd "$(dirname "$0")"

BIN="$HOME/.local/bin/homelab-stats-desktop"
AUTOSTART="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/homelab-stats.desktop"
DATA="local.homelab-stats"

fail() { echo "error: $1" >&2; exit 1; }
stop() { pkill -f "^$BIN" || true; }

[ "$(uname)" = Linux ] || fail "this script is for Linux"

if [ "${1:-}" = --uninstall ]; then
    stop
    rm -rf "$BIN" "$AUTOSTART" "${XDG_CONFIG_HOME:-$HOME/.config}/$DATA" \
        "${XDG_DATA_HOME:-$HOME/.local/share}/$DATA" "${XDG_CACHE_HOME:-$HOME/.cache}/$DATA"
    echo "The widget was removed."
    exit
fi

HOST="${1:-}"
case "$HOST" in
    "" | -* | *[!A-Za-z0-9@._-]*) fail "usage: ./install.sh USER@HOST" ;;
esac

echo "Checking the server..."
ssh -o BatchMode=yes -o ConnectTimeout=10 -- "$HOST" test -r /run/homelab-stats/report.json \
    || fail "couldn't read the report on $HOST. Check that SSH signs in without a password and the collector is installed"

echo "Building..."
npm ci
npm run tauri build -- --no-bundle

echo "Installing..."
stop
mkdir -p "$(dirname "$BIN")" "$(dirname "$AUTOSTART")"
install -m 755 src-tauri/target/release/homelab-stats-desktop "$BIN"
cat > "$AUTOSTART" <<ENTRY
[Desktop Entry]
Type=Application
Name=Homelab Stats
Exec=env HOMELAB_HOST=$HOST "$BIN"
ENTRY
HOMELAB_HOST="$HOST" nohup "$BIN" >/dev/null 2>&1 &
echo "Done. The widget is on your desktop."
