"""Turn sensor readings into the report that every widget shows. See docs/report.md.

Texts, thresholds and levels are decided here, so widgets only have to draw them.
"""
import os
import time

from . import sensors

VERSION = 1
LEVELS = ("unknown", "normal", "warning", "critical")


class Reporter:
    def __init__(self):
        self.cpu_usage = sensors.CpuUsage()
        self.disk_health = sensors.DiskHealth()

    def report(self):
        gauges = [
            {"id": "temperature", "label": "Temp", **attempt(lambda: temperature(sensors.cpu_celsius()))},
            {"id": "cpu", "label": "CPU", **attempt(lambda: cpu(self.cpu_usage()))},
            {"id": "memory", "label": "Memory", **attempt(lambda: memory(sensors.memory()))},
            {"id": "storage", "label": "Storage", **attempt(lambda: storage(sensors.fullest_volume()))},
        ]
        for gauge in gauges:
            gauge.setdefault("fraction", 0)
        facts = [
            {"id": "containers", "icon": "container", **attempt(lambda: containers(sensors.containers()))},
            {"id": "disk", "icon": "disk", **attempt(lambda: disk(self.disk_health()))},
            {"id": "power", "icon": "plug", **attempt(lambda: power(sensors.power()))},
            {"id": "network", "icon": "network", **attempt(lambda: network(sensors.network()))},
        ]
        return {
            "version": VERSION,
            "collected_at": int(time.time()),
            "hostname": os.uname().nodename,
            "uptime": uptime(sensors.uptime_seconds()),
            "level": max((item["level"] for item in gauges + facts), key=LEVELS.index),
            "gauges": gauges,
            "facts": facts,
        }


def attempt(describe):
    """One failing sensor shows as unknown, with the reason, and never hides the others."""
    try:
        return describe()
    except sensors.Unavailable as reason:
        return {"text": "–", "level": "unknown", "detail": str(reason)}
    except Exception as error:
        return {"text": "–", "level": "unknown", "detail": f"{type(error).__name__}: {error}"}


def gauge(value, unit, warning, critical, detail):
    return {
        "text": f"{value:.0f}{unit}",
        "fraction": round(min(max(value / 100, 0), 1), 3),
        "level": "critical" if value >= critical else "warning" if value >= warning else "normal",
        "detail": detail,
    }


def temperature(celsius):
    return gauge(celsius, "°", 75, 90, "CPU temperature in °C")


def cpu(percent):
    return gauge(percent, "%", 80, 95, "CPU in use")


def memory(reading):
    detail = f"{gigabytes(reading['used'])} of {gigabytes(reading['total'])} in use"
    return gauge(reading["percent"], "%", 80, 92, detail)


def storage(volume):
    return gauge(volume["percent"], "%", 80, 90, f"{gigabytes(volume['free'])} free on {volume['mount']}")


def containers(items):
    failing = [item for item in items if item["state"] != "running" or item["unhealthy"]]
    return {
        "text": f"{len(items) - len(failing)}/{len(items)}",
        "level": "warning" if failing else "normal",
        "detail": "\n".join(f"{item['name']}: {'unhealthy' if item['unhealthy'] else item['state']}"
                            for item in failing) or "All containers are running",
    }


def disk(disks):
    failed = [d["name"] for d in disks if d["passed"] is False]
    if failed:
        return {"text": "Failing", "level": "critical",
                "detail": f"{', '.join(failed)} failed the SMART check. Back up now."}
    unknown = [d["name"] for d in disks if d["passed"] is None]
    if unknown:
        return {"text": "No SMART", "level": "unknown", "detail": f"No SMART verdict for {', '.join(unknown)}"}
    wear = [f"{d['name']}: {d['wear']}% worn" for d in disks if d["wear"] is not None]
    return {"text": "Healthy", "level": "normal", "detail": "\n".join(wear) or "SMART check passed"}


def power(reading):
    if reading is None:
        return {"text": "AC", "level": "normal", "detail": "No battery"}
    if reading["on_ac"]:
        return {"text": "AC", "level": "normal", "detail": f"Plugged in, battery at {reading['battery']}%"}
    return {"icon": "battery", "text": f"{reading['battery']}%", "level": "warning", "detail": "Running on battery"}


def network(link):
    if link["wifi"]:
        return {"icon": "wifi", "text": "Wi-Fi", "level": "warning",
                "detail": f"On the Wi-Fi backup ({link['interface']})"}
    return {"icon": "ethernet", "text": "Ethernet", "level": "normal", "detail": link["interface"]}


def uptime(seconds):
    minutes = seconds // 60
    hours, days = minutes // 60, minutes // (24 * 60)
    if days:
        return f"Up {days}d {hours % 24}h"
    if hours:
        return f"Up {hours}h {minutes % 60}m"
    return f"Up {minutes}m"


def gigabytes(count):
    return f"{count / 1e9:.1f} GB"
