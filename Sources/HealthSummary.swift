import Foundation

enum Level: Int, Comparable {
    case unknown, normal, warning, critical

    static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
}

/// A ring on the widget.
struct Metric: Identifiable {
    let id: String
    let text: String
    let fraction: Double
    let level: Level
    let detail: String

    /// Values from `warning` up turn the ring orange, and from `critical` up, red.
    init(_ id: String, value: Double?, unit: String, warning: Double, critical: Double, detail: String) {
        self.id = id
        self.detail = detail
        guard let value else {
            text = "–"
            fraction = 0
            level = .unknown
            return
        }
        text = "\(Int(value.rounded()))\(unit)"
        fraction = min(max(value / 100, 0), 1)
        level = value >= critical ? .critical : value >= warning ? .warning : .normal
    }
}

/// An icon and a few words in the widget's bottom row.
struct Fact: Identifiable {
    let id: String
    let symbol: String
    let text: String
    let level: Level
    let detail: String
}

extension Health {
    var metrics: [Metric] {
        let fullest = storage?.max { $0.usedPercent < $1.usedPercent }
        return [
            Metric("Temp", value: cpuCelsius, unit: "°", warning: 75, critical: 90,
                  detail: "CPU temperature in °C"),
            Metric("CPU", value: cpuPercent, unit: "%", warning: 80, critical: 95,
                  detail: "CPU in use"),
            Metric("Memory", value: memory?.usedPercent, unit: "%", warning: 80, critical: 92,
                  detail: memory.map { "\(gigabytes($0.usedBytes)) of \(gigabytes($0.totalBytes)) in use" }
                      ?? "Memory in use"),
            Metric("Storage", value: fullest?.usedPercent, unit: "%", warning: 80, critical: 90,
                  detail: fullest.map { "\(gigabytes($0.freeBytes)) free on \($0.mount)" } ?? "Storage in use"),
        ]
    }

    var facts: [Fact] { [containerFact, diskFact, powerFact, networkFact].compactMap { $0 } }

    var level: Level { max(metrics.map(\.level).max() ?? .unknown, facts.map(\.level).max() ?? .unknown) }

    var uptime: String? {
        guard let uptimeSeconds else { return nil }
        let minutes = uptimeSeconds / 60, hours = minutes / 60, days = hours / 24
        if days > 0 { return "Up \(days)d \(hours % 24)h" }
        if hours > 0 { return "Up \(hours)h \(minutes % 60)m" }
        return "Up \(minutes)m"
    }

    private var containerFact: Fact {
        guard let containers else {
            return Fact(id: "containers", symbol: "shippingbox", text: "–", level: .unknown,
                        detail: problems["containers"] ?? "No container data")
        }
        let failing = containers.filter { $0.state != "running" || $0.unhealthy }
        let detail = failing.isEmpty
            ? "All containers are running"
            : failing.map { "\($0.name): \($0.unhealthy ? "unhealthy" : $0.state)" }.joined(separator: "\n")
        return Fact(id: "containers", symbol: "shippingbox",
                    text: "\(containers.count - failing.count)/\(containers.count)",
                    level: failing.isEmpty ? .normal : .warning, detail: detail)
    }

    private var diskFact: Fact {
        let disks = diskHealth ?? []
        if let failed = disks.first(where: { $0.passed == false }) {
            return Fact(id: "disk", symbol: "internaldrive", text: "Failing", level: .critical,
                        detail: "\(failed.disk) failed its SMART check. Back it up now.")
        }
        if disks.isEmpty || disks.contains(where: { $0.passed == nil }) {
            return Fact(id: "disk", symbol: "internaldrive", text: "No SMART", level: .unknown,
                        detail: problems["disk_health"] ?? "No disk health data")
        }
        let wear = disks.compactMap { disk in disk.wearPercent.map { "\(disk.disk): \(Int($0))% worn" } }
        return Fact(id: "disk", symbol: "internaldrive", text: "Healthy", level: .normal,
                    detail: wear.isEmpty ? "SMART check passed" : wear.joined(separator: "\n"))
    }

    private var powerFact: Fact? {
        guard let onAc = power?.onAc else { return nil }
        let battery = power?.batteryPercent.map { "\($0)%" }
        return onAc
            ? Fact(id: "power", symbol: "powerplug", text: "AC", level: .normal,
                   detail: "Plugged in" + (battery.map { ", battery at \($0)" } ?? ""))
            : Fact(id: "power", symbol: "battery.50percent", text: battery ?? "Battery", level: .warning,
                   detail: "Running on battery")
    }

    private var networkFact: Fact {
        guard let network else {
            return Fact(id: "network", symbol: "network", text: "–", level: .unknown,
                        detail: problems["network"] ?? "No network data")
        }
        return network.wifi
            ? Fact(id: "network", symbol: "wifi", text: "Wi-Fi", level: .warning,
                   detail: "On the Wi-Fi backup (\(network.interface))")
            : Fact(id: "network", symbol: "cable.connector", text: "Ethernet", level: .normal,
                   detail: network.interface)
    }
}

private func gigabytes(_ bytes: Int64) -> String {
    String(format: "%.1f GB", Double(bytes) / 1_000_000_000)
}

/// "just now", "5 min ago", "3 h ago", "2 d ago".
func timeAgo(_ date: Date, now: Date = Date()) -> String {
    let minutes = Int(now.timeIntervalSince(date)) / 60
    if minutes < 1 { return "just now" }
    if minutes < 60 { return "\(minutes) min ago" }
    if minutes < 24 * 60 { return "\(minutes / 60) h ago" }
    return "\(minutes / (24 * 60)) d ago"
}
