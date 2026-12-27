"""Read the server's sensors. Linux only, standard library only, and never writes.

Each reading is a plain value, or raises Unavailable with the reason.
"""
import json
import re
import shutil
import subprocess
import time
from pathlib import Path

SMART_INTERVAL = 60 * 60
CPU_SENSORS = ("k10temp", "zenpower", "coretemp", "cpu_thermal", "acpitz")
CPU_LABELS = ("Tctl", "Tdie", "Package id 0")


class Unavailable(Exception):
    """A metric this server doesn't have, with the reason."""


def read(path):
    return Path(path).read_text().strip()


def run(*command):
    try:
        return subprocess.run(command, capture_output=True, text=True, timeout=6, stdin=subprocess.DEVNULL)
    except FileNotFoundError:
        raise Unavailable(f"{command[0]} is not installed") from None
    except subprocess.TimeoutExpired:
        raise Unavailable(f"{command[0]} took too long to answer") from None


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


class CpuUsage:
    """CPU use since the previous call, or since boot on the first one."""

    def __init__(self):
        self.total = self.idle = 0

    def __call__(self):
        fields = [int(n) for n in read("/proc/stat").splitlines()[0].split()[1:9]]
        total, idle = sum(fields), fields[3] + fields[4]  # idle + iowait
        elapsed, rested = total - self.total, idle - self.idle
        self.total, self.idle = total, idle
        return percent(elapsed - rested, elapsed)


def memory():
    info = {}
    for line in read("/proc/meminfo").splitlines():
        key, value = line.split(":")
        info[key] = int(value.split()[0]) * 1024
    total, used = info["MemTotal"], info["MemTotal"] - info["MemAvailable"]
    return {"used": used, "total": total, "percent": percent(used, total)}


def fullest_volume():
    volumes = []
    for line in read("/proc/mounts").splitlines():
        device, mount, kind = line.split()[:3]
        if not device.startswith("/dev/") or device.startswith("/dev/loop"):
            continue
        if kind in ("squashfs", "iso9660"):
            continue  # Read-only images are always 100% full.
        mount = re.sub(r"\\(\d{3})", lambda m: chr(int(m.group(1), 8)), mount)
        try:
            usage = shutil.disk_usage(mount)
        except OSError:
            continue
        if usage.total:
            # Same as df: blocks reserved for root count as neither used nor free.
            volumes.append({"mount": mount, "free": usage.free,
                            "percent": percent(usage.used, usage.used + usage.free)})
    if not volumes:
        raise Unavailable("no disk volumes found")
    return max(volumes, key=lambda volume: volume["percent"])


def containers():
    result = run("docker", "ps", "--all", "--no-trunc", "--format", "{{.Names}}\t{{.State}}\t{{.Status}}")
    if result.returncode:
        raise Unavailable(result.stderr.strip()[-200:])
    items = []
    for line in result.stdout.splitlines():
        name, state, status = line.split("\t")
        items.append({"name": name, "state": state, "unhealthy": "(unhealthy)" in status})
    return items


class DiskHealth:
    """SMART verdict per disk, checked once an hour. smartctl needs root."""

    def __init__(self):
        self.disks = []
        self.next_check = 0

    def __call__(self):
        if time.monotonic() >= self.next_check:
            self.disks = [self.check(block.name) for block in sorted(Path("/sys/block").iterdir())
                          if re.fullmatch(r"sd[a-z]+|nvme\d+n\d+", block.name)]
            self.next_check = time.monotonic() + SMART_INTERVAL
        if not self.disks:
            raise Unavailable("no disk that supports SMART")
        return self.disks

    @staticmethod
    def check(disk):
        # smartctl uses its exit status for disk warnings, so only its output counts.
        report = json.loads(run("smartctl", "--json", "-H", "-A", f"/dev/{disk}").stdout)
        return {
            "name": disk,
            "passed": report.get("smart_status", {}).get("passed"),
            "wear": report.get("nvme_smart_health_information_log", {}).get("percentage_used"),
        }


def power():
    """A laptop's charger and battery, or None on a machine without a battery."""
    battery, on_ac = None, False
    for supply in Path("/sys/class/power_supply").glob("*"):
        kind = read(supply / "type")
        if kind == "Mains":
            on_ac = on_ac or read(supply / "online") == "1"
        elif kind == "Battery" and supply.name.startswith("BAT"):  # Not a wireless mouse's.
            battery = int(read(supply / "capacity"))
    return None if battery is None else {"on_ac": on_ac, "battery": battery}


def network():
    """Which link carries traffic."""
    routes = [line.split() for line in read("/proc/net/route").splitlines()[1:]]
    defaults = [r for r in routes if r[1] == "00000000" and r[7] == "00000000"]
    if not defaults:
        raise Unavailable("no default route")
    name = min(defaults, key=lambda r: int(r[6]))[0]
    return {"interface": name, "wifi": Path(f"/sys/class/net/{name}/wireless").exists()}


def uptime_seconds():
    return int(float(read("/proc/uptime").split()[0]))
