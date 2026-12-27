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

There are no published downloads, so build the package on the computer that will use it. You need Node.js, [Rust](https://rustup.rs) and [Tauri's system packages](https://v2.tauri.app/start/prerequisites/).

    cd desktop
    npm install
    npm run tauri build

This makes a `.deb` and an AppImage on Linux, or a `.dmg` on macOS, in `src-tauri/target/release/bundle`. Install it, open Homelab Stats, and enter the server's address as `USER@HOST` or a name from `~/.ssh/config`. From then on, it starts at login.

Drag the widget to move it. Right-click it to change the server or quit.

It works on GNOME and KDE, on Wayland and X11. On Wayland it runs through XWayland, because Wayland doesn't let an app place its own window. On GNOME, "Show desktop" hides it with the other windows.

### Access to the server

The setup uses your password once, or a key you already use, to add a new key to `~/.ssh/authorized_keys` on the server. The password is never saved. The server lets this key read the report and nothing else, so it can't open a shell. To take the access away, delete the line that ends in `homelab-stats`.

## Develop

    cd collector
    python3 -m unittest
    python3 -m homelab_stats    # prints one report from this machine

    cd desktop
    npm install
    npm run tauri dev

- `sensors.py` reads the machine, and `report.py` turns the readings into texts and levels.
- `Widget.tsx` and `widget.css` hold the design, `Setup.tsx` is the setup screen, and `ssh.rs` installs the key and reads the report.
