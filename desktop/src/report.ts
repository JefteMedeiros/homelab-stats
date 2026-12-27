import { invoke } from "@tauri-apps/api/core";

export type Level = "unknown" | "normal" | "warning" | "critical";

export interface Gauge {
  id: string;
  label: string;
  text: string;
  fraction: number;
  level: Level;
  detail: string;
}

export interface Fact {
  id: string;
  icon: string;
  text: string;
  level: Level;
  detail: string;
}

/** The server's report, described in docs/report.md. The server decides every text and level. */
export interface Report {
  version: number;
  collected_at: number;
  hostname: string;
  uptime: string;
  level: Level;
  gauges: Gauge[];
  facts: Fact[];
}

const VERSION = 1;

export async function readReport(): Promise<Report> {
  const report = await invoke<Report>("read_report");
  if (report.version !== VERSION) throw "The server and this widget are on different versions";
  return report;
}
