# Homelab Widget

A macOS desktop widget (macOS 26 or later) that shows the health of a Linux server over SSH, every 5 seconds.

## Install

You need Apple's compiler (Xcode or `xcode-select --install`) and SSH access to the server without a password prompt.

    ./install.sh USER@HOST

Run it again to update the widget or change the server. `./install.sh --uninstall` removes it.

For disk health, copy `server/setup-disk-health.sh` to the server and run it once with `sudo`. It installs `smartmontools` and an hourly timer.

Drag the widget to move it. An outline shows where it will land, on the same grid as Apple's widgets. Right-click for its status, refresh and quit.

## How it works

- `server/collect.py` is sent over SSH and run on each reading, so nothing is installed on the server for it. It only reads.
- `Sources/ServerConnection.swift` runs `ssh` and `HealthMonitor.swift` repeats it.
- `Sources/Health.swift` is the report. `HealthSummary.swift` turns it into what the widget shows, including when a value goes orange or red.
- `Sources/WidgetView.swift` holds the design. Sizes are in `Frame`, at the top.
- `Sources/WidgetHostingView.swift` handles dragging. `WidgetGrid.swift` finds the free spot next to Apple's widgets, which `AppleWidgets.swift` locates.
