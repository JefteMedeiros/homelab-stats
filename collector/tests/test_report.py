import unittest
from unittest import mock

from homelab_stats import report, sensors


class GaugeTest(unittest.TestCase):
    def test_level_changes_at_each_threshold(self):
        levels = [report.temperature(celsius)["level"] for celsius in (74.9, 75, 89.9, 90)]
        self.assertEqual(levels, ["normal", "warning", "warning", "critical"])

    def test_fraction_stays_within_the_ring(self):
        self.assertEqual(report.temperature(120)["fraction"], 1)

    def test_memory_and_storage_explain_themselves(self):
        self.assertEqual(report.memory({"used": 3.4e9, "total": 18.7e9, "percent": 18.3})["detail"],
                         "3.4 GB of 18.7 GB in use")
        self.assertEqual(report.storage({"mount": "/", "free": 165.8e9, "percent": 26})["detail"],
                         "165.8 GB free on /")


class FactTest(unittest.TestCase):
    def test_containers_count_stopped_and_unhealthy_as_failing(self):
        fact = report.containers([
            {"name": "web", "state": "running", "unhealthy": False},
            {"name": "db", "state": "running", "unhealthy": True},
            {"name": "job", "state": "exited", "unhealthy": False},
        ])
        self.assertEqual(fact, {"text": "1/3", "level": "warning", "detail": "db: unhealthy\njob: exited"})

    def test_a_failed_disk_outranks_one_without_a_verdict(self):
        disks = [{"name": "sda", "passed": None, "wear": None}, {"name": "sdb", "passed": False, "wear": None}]
        self.assertEqual(report.disk(disks)["level"], "critical")
        self.assertEqual(report.disk(disks[:1])["level"], "unknown")

    def test_battery_and_wifi_are_warnings_with_their_own_icon(self):
        battery = report.power({"on_ac": False, "battery": 61})
        wifi = report.network({"interface": "wlan0", "wifi": True})
        self.assertEqual((battery["icon"], battery["level"]), ("battery", "warning"))
        self.assertEqual((wifi["icon"], wifi["level"]), ("wifi", "warning"))

    def test_a_desktop_without_a_battery_is_on_ac(self):
        self.assertEqual(report.power(None)["level"], "normal")


class ReportTest(unittest.TestCase):
    def test_uptime(self):
        self.assertEqual([report.uptime(s) for s in (59, 2359, 7500, 97200)],
                         ["Up 0m", "Up 39m", "Up 2h 5m", "Up 1d 3h"])

    def test_one_broken_sensor_is_unknown_and_the_rest_still_report(self):
        readings = {
            "cpu_celsius": 91, "memory": {"used": 1, "total": 2, "percent": 50},
            "fullest_volume": {"mount": "/", "free": 1, "percent": 10},
            "power": None, "network": {"interface": "eth0", "wifi": False}, "uptime_seconds": 60,
        }
        patches = [mock.patch.object(sensors, name, return_value=value) for name, value in readings.items()]
        patches.append(mock.patch.object(sensors, "containers", side_effect=sensors.Unavailable("no docker")))
        for patch in patches:
            patch.start()
            self.addCleanup(patch.stop)
        reporter = report.Reporter()
        reporter.disk_health = mock.Mock(side_effect=ValueError("bad json"))

        result = reporter.report()

        facts = {fact["id"]: fact for fact in result["facts"]}
        self.assertEqual(facts["containers"]["detail"], "no docker")
        self.assertEqual(facts["disk"]["detail"], "ValueError: bad json")
        self.assertEqual(facts["network"]["level"], "normal")
        self.assertEqual(result["level"], "critical")


if __name__ == "__main__":
    unittest.main()
