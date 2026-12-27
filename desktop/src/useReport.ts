import { useEffect, useState } from "react";
import { readReport, type Report } from "./report";

const INTERVAL = 5_000;
/** One slow reading shouldn't flash "Offline", so wait for this long without a new report. */
const PATIENCE = 15_000;

interface Health {
  report?: Report;
  lastSeen?: number;
  error?: string;
}

function savedLastSeen() {
  return Number(localStorage.getItem("lastSeen")) || undefined;
}

/** Reads the server on a loop and keeps the last report for when it's offline. */
export function useReport() {
  const [health, setHealth] = useState<Health>(() => ({ lastSeen: savedLastSeen() }));

  useEffect(() => {
    let timer: number;
    let active = true;

    async function refresh() {
      const result = await readReport().then(
        (report) => ({ report }),
        (error) => ({ error: String(error) }),
      );
      if (!active) return;
      setHealth((previous) => next(previous, result));
      timer = window.setTimeout(refresh, INTERVAL);
    }

    refresh();
    return () => {
      active = false;
      clearTimeout(timer);
    };
  }, []);

  useEffect(() => {
    if (health.lastSeen) localStorage.setItem("lastSeen", String(health.lastSeen));
  }, [health.lastSeen]);

  const { report, lastSeen, error } = health;
  const online = report !== undefined && lastSeen !== undefined && Date.now() - lastSeen < PATIENCE;
  return { report, lastSeen, error, online };
}

function next(previous: Health, result: { report: Report } | { error: string }): Health {
  if ("error" in result) return { ...previous, error: result.error };
  // The file stays there if the collector stops, so only a new report counts as a sign of life.
  const isNew = result.report.collected_at !== previous.report?.collected_at;
  return { report: result.report, lastSeen: isNew ? Date.now() : previous.lastSeen };
}
