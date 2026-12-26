#!/usr/bin/env python3
"""Print the health of a Linux server as one JSON object.

Read-only, standard library only. Nothing has to be installed on the server:
    ssh USER@HOST python3 - < collect.py

A metric that can't be read is null, with the reason under "problems", so one
missing sensor never hides the others.
"""
import json
import os
import re
import shutil
import subprocess
import time
from pathlib import Path

os.environ["LC_ALL"] = "C"

SMART_REPORTS = Path("/run/homelab-health")
SMART_MAX_AGE = 3 * 60 * 60  # The timer runs hourly.
CPU_SENSORS = ("k10temp", "zenpower", "coretemp", "cpu_thermal", "acpitz")
CPU_LABELS = ("Tctl", "Tdie", "Package id 0")
problems = {}


class Unavailable(Exception):
    """A metric this server doesn't have, with the reason."""


def read(path):
    return Path(path).read_text().strip()


def run(*command, timeout=6):
    return subprocess.run(command, capture_output=True, text=True, timeout=timeout,
                          stdin=subprocess.DEVNULL)


def percent(used, total):
    return round(100 * used / total, 1)


def cpu_celsius():
    readings = []
    for source in sorted(Path("/sys/class/hwmon").glob("hwmon*/temp*_input")):
        try:
            label = source.with_name(source.name.replace("_input", "_label"))
            readings.append((read(source.with_name("name")), read(label) if label.exists() else None,
                             round(int(read(source)) / 1000, 1)))
        except (OSError, ValueError):
            continue  # Some sensors refuse reads while their device sleeps.
    for sensor in CPU_SENSORS:
        matches = [(label, celsius) for chip, label, celsius in readings if chip == sensor]
        if matches:
            return next((celsius for label, celsius in matches if label in CPU_LABELS), matches[0][1])
    raise Unavailable("no CPU temperature sensor found")


def cpu_percent():
    def sample():
        fields = [int(n) for n in read("/proc/stat").splitlines()[0].split()[1:9]]
        return sum(fields), fields[3] + fields[4]  # total, idle + iowait

    total_a, idle_a = sample()
    time.sleep(0.5)
    total_b, idle_b = sample()
    total = total_b - total_a
    return percent(total - (idle_b - idle_a), total)


def memory():
    info = {}
    for line in read("/proc/meminfo").splitlines():
        key, value = line.split(":")
        info[key] = int(value.split()[0]) * 1024
    used = info["MemTotal"] - info["MemAvailable"]
    return {
        "total_bytes": info["MemTotal"],
        "used_bytes": used,
        "used_percent": percent(used, info["MemTotal"]),
    }


def storage():
    volumes, seen = [], set()
    for line in read("/proc/mounts").splitlines():
        device, mount, kind = line.split()[:3]
        if not device.startswith("/dev/") or device.startswith("/dev/loop") or device in seen:
            continue
        if kind in ("squashfs", "iso9660"):
            continue  # Read-only images are always 100% full.
        mount = re.sub(r"\\(\d{3})", lambda m: chr(int(m.group(1), 8)), mount)
        try:
            usage = shutil.disk_usage(mount)
        except OSError:
            continue
        if not usage.total:
            continue
        seen.add(device)
        volumes.append({
            "mount": mount,
            "free_bytes": usage.free,
            # Same as df: blocks reserved for root count as neither used nor free.
            "used_percent": percent(usage.used, usage.used + usage.free),
        })
    return volumes


def containers():
    if not shutil.which("docker"):
        raise Unavailable("docker not found")
    result = run("docker", "ps", "--all", "--no-trunc", "--format", "{{.Names}}\t{{.State}}\t{{.Status}}")
    if result.returncode:
        raise Unavailable(result.stderr.strip()[-200:])
    items = []
    for line in result.stdout.splitlines():
        name, state, status = line.split("\t")
        items.append({"name": name, "state": state, "unhealthy": "(unhealthy)" in status})
    return items


def disk_health():
    """SMART verdict per disk, from the reports that setup-disk-health.sh schedules.

    smartctl needs root. A root timer on the server writes the reports, so this
    script, and whoever runs it, never needs more than read access.
    """
    files = sorted(SMART_REPORTS.glob("*.json"))
    if not files:
        raise Unavailable("no SMART report yet (run setup-disk-health.sh on the server)")
    found = []
    for file in files:
        report = json.loads(file.read_text())
        passed = report.get("smart_status", {}).get("passed")
        if time.time() - file.stat().st_mtime > SMART_MAX_AGE:
            problems["disk_health"] = f"{file.stem}: the SMART report is out of date"
            passed = None
        elif passed is None:
            problems["disk_health"] = f"{file.stem}: smartctl gave no verdict"
        found.append({
            "disk": file.stem,
            "passed": passed,
            "wear_percent": report.get("nvme_smart_health_information_log", {}).get("percentage_used"),
        })
    return found


def power():
    """Laptop only: a server running on battery usually means a power cut."""
    result = {"on_ac": None, "battery_percent": None}
    for supply in sorted(Path("/sys/class/power_supply").glob("*")):
        try:
            kind = read(supply / "type")
            if kind == "Mains":
                result["on_ac"] = bool(result["on_ac"]) or read(supply / "online") == "1"
            elif kind == "Battery" and result["battery_percent"] is None:
                result["battery_percent"] = int(read(supply / "capacity"))
        except (OSError, ValueError):
            continue
    return result


def network():
    """Which link carries traffic: Ethernet, or the Wi-Fi backup."""
    routes = [line.split() for line in read("/proc/net/route").splitlines()[1:]]
    defaults = [r for r in routes if r[1] == "00000000" and r[7] == "00000000"]
    if not defaults:
        raise Unavailable("no default route")
    name = min(defaults, key=lambda r: int(r[6]))[0]
    return {"interface": name, "wifi": Path(f"/sys/class/net/{name}/wireless").exists()}


def main():
    report = {"hostname": os.uname().nodename}
    for name, collect in {
        "uptime_seconds": lambda: int(float(read("/proc/uptime").split()[0])),
        "cpu_celsius": cpu_celsius, "cpu_percent": cpu_percent, "memory": memory, "storage": storage,
        "containers": containers, "disk_health": disk_health, "power": power, "network": network,
    }.items():
        report[name] = None
        try:
            report[name] = collect()
        except Unavailable as reason:
            problems[name] = str(reason)
        except Exception as error:
            problems[name] = f"{type(error).__name__}: {error}"
    report["problems"] = problems
    print(json.dumps(report, indent=2))


main()
