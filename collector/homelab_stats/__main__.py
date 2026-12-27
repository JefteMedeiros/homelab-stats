"""Collect the server's health.

    python3 -m homelab_stats          print one report
    python3 -m homelab_stats FILE     keep FILE up to date, every 5 seconds
"""
import json
import os
import sys
import time

from .report import Reporter

INTERVAL = 5


def main():
    reporter = Reporter()
    if len(sys.argv) < 2:
        print(json.dumps(reporter.report(), indent=2, ensure_ascii=False))
        return
    path = sys.argv[1]
    while True:
        with open(f"{path}.tmp", "w", encoding="utf-8") as file:
            json.dump(reporter.report(), file, ensure_ascii=False)
        os.replace(f"{path}.tmp", path)  # Readers never see half a report.
        time.sleep(INTERVAL)


main()
