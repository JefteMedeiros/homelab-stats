# Homelab Stats

Shows the health of a Linux server in a desktop widget.

- **`collector/`** is a small collector that runs on the server. It reads the sensors every 5 seconds and decides what is normal, a warning or critical.
- **`mac/`** is the macOS widget. It only reads the collector's report over SSH and draws it.
- **`desktop/`** is a trial of the same widget in Tauri and React, for Linux.
- **[`docs/report.md`](docs/report.md)** describes the report, for building a widget on another platform.

## Install the collector

The server needs Python 3 and systemd. From this folder:

    scp -r collector USER@HOST:
    ssh -t USER@HOST sudo sh collector/install.sh

It runs as a systemd service and installs `smartmontools` if it's missing. Run both commands again to update it. `sudo sh collector/install.sh --uninstall` removes it.

## Install the Mac widget

You need macOS 26 or later, Apple's compiler (Xcode or `xcode-select --install`) and SSH access to the server without a password prompt.

    mac/install.sh USER@HOST

Run it again to update the widget or change the server. `mac/install.sh --uninstall` removes it.

Drag the widget to move it. An outline shows where it will land, on the same grid as Apple's widgets. Right-click for its status, refresh and quit.

## Try the Tauri widget

You need Node.js, [Rust](https://rustup.rs) and, on Linux, [Tauri's system packages](https://v2.tauri.app/start/prerequisites/#linux). It runs on macOS too, to compare the two.

    cd desktop
    npm install
    HOMELAB_HOST=USER@HOST npm run tauri dev

## Develop

    cd collector
    python3 -m unittest
    python3 -m homelab_stats    # prints one report from this machine

- `sensors.py` reads the machine, and `report.py` turns the readings into texts and levels.
- On the Mac, `WidgetView.swift` holds the design, `WidgetHostingView.swift` the dragging, and `WidgetGrid.swift` with `AppleWidgets.swift` find the free spot next to Apple's widgets.
