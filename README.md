# Homelab Stats

Shows the health of a Linux server in a desktop widget.

- **`collector/`** is a small collector that runs on the server. It reads the sensors every 5 seconds and decides what is normal, a warning or critical.
- **`desktop/`** is the widget for Linux and macOS, made with Tauri and React. It only reads the collector's report over SSH and draws it.
- **[`docs/report.md`](docs/report.md)** describes the report, for building a widget on another platform.

## Install the collector

The widget's setup can do this for you. To do it by hand, or to update the collector later, run this from this folder:

    scp -r collector USER@HOST:
    ssh -t USER@HOST sudo sh collector/install.sh

The server needs Debian or Ubuntu, Python 3, systemd and `sudo`. The collector runs as a systemd service, as root because reading the disk's health needs it. This also installs `smartmontools` if it's missing. `sudo sh collector/install.sh --uninstall` removes it.

## Install the widget

There are no published downloads, so build the package on the computer that will use it. You need Node.js, [Rust](https://rustup.rs) and [Tauri's system packages](https://v2.tauri.app/start/prerequisites/).

    cd desktop
    npm install
    npm run tauri build

This makes a `.deb` and an AppImage on Linux, or a `.dmg` on macOS, in `src-tauri/target/release/bundle`. Install it, open Homelab Stats, and enter the server's address as `USER@HOST` or a name from `~/.ssh/config`. If the server has no collector, the setup asks before installing it with `sudo`. From then on, the widget starts at login.

Drag the widget to move it. An outline shows where it will land: on the same grid as Apple's widgets on macOS, or on a grid that starts at the top left of the screen on Linux. Right-click it to change the server or quit.

It works on GNOME and KDE, on Wayland and X11. On Wayland it runs through XWayland, because Wayland doesn't let an app place its own window. On GNOME, "Show desktop" hides it with the other windows.

### Access to the server

The setup uses your password, or a key you already use, to add a new key to `~/.ssh/authorized_keys` on the server. The password is never saved. The server lets this key read the report and nothing else, so it can't open a shell. To take the access away, delete the line that ends in `homelab-stats`.

## Develop

    cd collector
    python3 -m unittest
    python3 -m homelab_stats    # prints one report from this machine

    cd desktop
    npm install
    npm run tauri dev

- `sensors.py` reads the machine, and `report.py` turns the readings into texts and levels.
- `Widget.tsx` and `widget.css` hold the design, `Setup.tsx` is the setup screen,
  `drag.ts` and `grid.ts` move the widget, `desktop.rs` keeps it on the desktop and finds Apple's widgets, `outline.rs` shows where it will land, `ssh.rs` installs the key and reads the report, and `collector.rs` holds the copy of the collector that the setup installs.
