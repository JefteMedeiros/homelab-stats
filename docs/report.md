# The report

The collector writes one JSON file on the server, `/run/homelab-stats/report.json`, every 5 seconds. Widgets read that file and draw it. They don't calculate anything.

Any user on the server can read the file. The widgets do it over SSH:

    ssh USER@HOST cat /run/homelab-stats/report.json

## Example

```json
{
  "version": 1,
  "collected_at": 1798319435,
  "hostname": "server",
  "uptime": "Up 3d 4h",
  "level": "warning",
  "gauges": [
    {"id": "temperature", "label": "Temp", "text": "43°", "fraction": 0.43, "level": "normal", "detail": "CPU temperature in °C"}
  ],
  "facts": [
    {"id": "network", "icon": "wifi", "text": "Wi-Fi", "level": "warning", "detail": "On the Wi-Fi backup (wlan0)"}
  ]
}
```

## Fields

| Field | Meaning |
| --- | --- |
| `version` | Goes up only when a change would break existing widgets. New fields don't change it, so ignore the ones you don't know. |
| `collected_at` | Unix time of the reading, on the server's clock. |
| `level` | The worst level in the report. |
| `gauges` | Rings, in display order. `fraction` goes from 0 to 1. |
| `facts` | Short texts with an icon, in display order. |
| `detail` | A longer explanation, for a tooltip. It can have several lines. |

- **Levels:** `unknown`, `normal`, `warning` and `critical`. An `unknown` item has `–` or a short text, and its `detail` says why.
- **Icons:** `container`, `disk`, `plug`, `battery`, `ethernet`, `wifi` and `network`. Each widget picks its own drawing for them, with a fallback for new ones.

## Offline

A server that is off can't say so. A widget should show it as offline when `collected_at` hasn't changed for 15 seconds, which also covers a collector that stopped. Compare it with the previous reading instead of with the local clock, because the two clocks can differ.
