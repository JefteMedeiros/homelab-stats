import {
  BatteryMedium,
  Circle,
  EthernetPort,
  HardDrive,
  type LucideIcon,
  Network,
  Package,
  Plug,
  Wifi,
} from "lucide-react";
import type { Fact, Gauge } from "./report";
import { startDrag } from "./drag";
import { useReport } from "./useReport";

const ICONS: Record<string, LucideIcon> = {
  container: Package,
  disk: HardDrive,
  plug: Plug,
  battery: BatteryMedium,
  ethernet: EthernetPort,
  wifi: Wifi,
  network: Network,
};

const PLACEHOLDERS: Gauge[] = ["Temp", "CPU", "Memory", "Storage"].map((label) => ({
  id: label,
  label,
  text: "–",
  fraction: 0,
  level: "unknown",
  detail: "Waiting for the server",
}));

export function Widget() {
  const { report, lastSeen, error, online } = useReport();

  return (
    <main className="widget" data-online={online} onPointerDown={startDrag}>
      <header>
        <span className="dot" data-level={online ? report?.level : "unknown"} />
        <strong>{report?.hostname ?? "Homelab"}</strong>
        <span className="label">{online ? report?.uptime : "Offline"}</span>
      </header>
      <section className="gauges">
        {(report?.gauges ?? PLACEHOLDERS).map((gauge) => (
          <Ring key={gauge.id} gauge={gauge} />
        ))}
      </section>
      <footer className="label" title={online ? undefined : error}>
        {online
          ? report?.facts.map((fact) => <FactItem key={fact.id} fact={fact} />)
          : lastSeen
            ? `Last seen ${timeAgo(lastSeen)}`
            : (error ?? "Connecting…")}
      </footer>
    </main>
  );
}

function Ring({ gauge }: { gauge: Gauge }) {
  return (
    <figure title={gauge.detail} data-level={gauge.level}>
      <svg viewBox="0 0 60 60" aria-hidden>
        <circle className="track" cx="30" cy="30" r="27" />
        {gauge.fraction > 0 && (
          <circle className="value" cx="30" cy="30" r="27" pathLength="1" strokeDasharray={`${gauge.fraction} 1`} />
        )}
      </svg>
      <span className="reading">{gauge.text}</span>
      <figcaption className="label">{gauge.label}</figcaption>
    </figure>
  );
}

function FactItem({ fact }: { fact: Fact }) {
  const Icon = ICONS[fact.icon] ?? Circle;
  return (
    <span className="fact" title={fact.detail} data-level={fact.level}>
      <Icon size={13} aria-hidden />
      {fact.text}
    </span>
  );
}

function timeAgo(time: number) {
  const minutes = Math.floor((Date.now() - time) / 60_000);
  if (minutes < 1) return "just now";
  if (minutes < 60) return `${minutes} min ago`;
  if (minutes < 24 * 60) return `${Math.floor(minutes / 60)} h ago`;
  return `${Math.floor(minutes / (24 * 60))} d ago`;
}
