# Homelab Stats

Shows the health of a Linux server in a desktop widget.

- **`collector/`** is a small collector that runs on the server. It reads the sensors every 5 seconds and decides what is normal, a warning or critical.
- **`desktop/`** is the widget for Linux and macOS, made with Tauri and React. It only reads the collector's report over SSH and draws it.
- **[`docs/report.md`](docs/report.md)** describes the report, for building a widget on another platform.

## Install the collector

The server needs Python 3 and systemd. From this folder:

    scp -r collector USER@HOST:
    ssh -t USER@HOST sudo sh collector/install.sh

It runs as a systemd service and installs `smartmontools` if it's missing. Run both commands again to update it. `sudo sh collector/install.sh --uninstall` removes it.

## Install the widget

You need Node.js, [Rust](https://rustup.rs), [Tauri's system packages](https://v2.tauri.app/start/prerequisites/) and SSH access to the server without a password prompt. On Linux:

    desktop/install.sh USER@HOST

Run it again to update the widget or change the server. `desktop/install.sh --uninstall` removes it.

It works on GNOME and KDE, on Wayland and X11. Drag the widget to move it. On Wayland it runs through XWayland, because Wayland doesn't let an app place its own window. On GNOME, "Show desktop" hides it with the other windows.

On macOS there is no installer yet. Run it from the source, as below.

## Develop

    cd collector
    python3 -m unittest
    python3 -m homelab_stats    # prints one report from this machine

    cd desktop
    npm install
    HOMELAB_HOST=USER@HOST npm run tauri dev

- `sensors.py` reads the machine, and `report.py` turns the readings into texts and levels.
- `Widget.tsx` and `widget.css` hold the design, and `ssh.rs` reads the report.
