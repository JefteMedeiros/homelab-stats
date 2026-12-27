#!/bin/sh
# Installs the collector on a Debian or Ubuntu server and starts it.
#
#   sudo sh install.sh               install or update
#   sudo sh install.sh --uninstall   remove it
set -eu
cd "$(dirname "$0")"

LIBRARY=/usr/local/lib/homelab-stats
UNIT=/etc/systemd/system/homelab-stats.service

[ "$(id -u)" -eq 0 ] || { echo "Run this with sudo." >&2; exit 1; }

if [ "${1:-}" = --uninstall ]; then
    systemctl disable --now homelab-stats.service
    rm -rf "$LIBRARY" "$UNIT"
    systemctl daemon-reload
    echo "The collector was removed."
    exit
fi

command -v smartctl >/dev/null || { apt-get update && apt-get install -y smartmontools; }

systemctl stop homelab-stats.service 2>/dev/null || true
rm -rf "$LIBRARY"
mkdir -p "$LIBRARY"
cp -r homelab_stats "$LIBRARY/"
cp homelab-stats.service "$UNIT"
systemctl daemon-reload
systemctl enable --now homelab-stats.service

# systemd removes the report when the service stops, so finding one means the new version works.
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    sleep 1
    if [ -s /run/homelab-stats/report.json ]; then
        echo "Done. The collector is running."
        exit
    fi
done
journalctl -u homelab-stats.service -n 20 --no-pager >&2
exit 1
