#!/bin/sh
# Run once on the Debian server, as root:  sudo sh setup-disk-health.sh
#
# Installs smartmontools and an hourly timer that saves each disk's SMART report
# to /run/homelab-health, where the widget's normal user can read it.
#
# To undo: systemctl disable --now homelab-disk-health.timer
#          rm /etc/systemd/system/homelab-disk-health.* /usr/local/sbin/homelab-disk-health
set -eu

[ "$(id -u)" -eq 0 ] || { echo "Run this with sudo." >&2; exit 1; }
command -v smartctl >/dev/null || { apt-get update && apt-get install -y smartmontools; }

cat > /usr/local/sbin/homelab-disk-health <<'SCRIPT'
#!/bin/sh
# Saves a SMART report per disk. Written by setup-disk-health.sh.
for path in /sys/block/nvme*n* /sys/block/sd*; do
    [ -e "$path" ] || continue
    disk=${path##*/}
    # smartctl uses its exit status for disk warnings, so a non-zero one is still a report.
    smartctl --json -H -A "/dev/$disk" > "/run/homelab-health/$disk.tmp" || true
    mv "/run/homelab-health/$disk.tmp" "/run/homelab-health/$disk.json"
done
SCRIPT
chmod 755 /usr/local/sbin/homelab-disk-health

cat > /etc/systemd/system/homelab-disk-health.service <<'UNIT'
[Unit]
Description=Save disk SMART reports for the homelab widget

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/homelab-disk-health
RuntimeDirectory=homelab-health
RuntimeDirectoryPreserve=yes
UMask=0022
UNIT

cat > /etc/systemd/system/homelab-disk-health.timer <<'UNIT'
[Unit]
Description=Check disk health every hour

[Timer]
OnBootSec=1min
OnUnitActiveSec=1h

[Install]
WantedBy=timers.target
UNIT

systemctl daemon-reload
systemctl enable --now homelab-disk-health.timer
systemctl start homelab-disk-health.service
ls -l /run/homelab-health
