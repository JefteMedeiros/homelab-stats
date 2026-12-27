import SwiftUI

/// The size and shape of Apple's medium widget.
enum Frame {
    static let size = CGSize(width: WidgetGrid.span(2), height: WidgetGrid.span(1))
    static let shape = RoundedRectangle(cornerRadius: 27, style: .continuous)
    static let padding: CGFloat = 18
}

struct WidgetView: View {
    @ObservedObject var monitor: HealthMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer(minLength: 0)
            rings
            Spacer(minLength: 0)
            footer
        }
        .padding(Frame.padding)
        .frame(width: Frame.size.width, height: Frame.size.height)
        // Glass ignores how dark its own tint is, so this layer is what darkens it.
        .background(.black.opacity(0.6))
        .glassEffect(.clear, in: Frame.shape)
        // Glass draws a dark line around its shape, which Apple's widgets don't have.
        .clipShape(Frame.shape)
        .environment(\.colorScheme, .dark)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(monitor.isOnline ? (monitor.report?.level ?? .unknown).color : Color.secondary)
                .frame(width: 8, height: 8)
            Text(monitor.name)
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            Text(monitor.isOnline ? (monitor.report?.uptime ?? "") : "Offline")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.label)
        }
        .lineLimit(1)
    }

    private var rings: some View {
        HStack(spacing: 0) {
            let gauges = monitor.report?.gauges ?? Report.Gauge.placeholders
            ForEach(gauges) { gauge in
                if gauge.id != gauges.first?.id { Spacer(minLength: 0) }
                RingView(gauge: gauge)
            }
        }
        .opacity(monitor.isOnline ? 1 : 0.4)
    }

    @ViewBuilder
    private var footer: some View {
        if monitor.isOnline, let facts = monitor.report?.facts {
            HStack(spacing: 0) {
                ForEach(facts) { fact in
                    if fact.id != facts.first?.id { Spacer(minLength: 0) }
                    FactView(fact: fact)
                }
            }
        } else {
            Text(offlineMessage)
                .font(.system(size: 11))
                .foregroundStyle(Color.label)
                .lineLimit(1)
                .help(monitor.errorMessage ?? "")
        }
    }

    private var offlineMessage: String {
        if let lastSeen = monitor.lastSeen { return "Last seen \(timeAgo(lastSeen))" }
        return monitor.errorMessage ?? "Connecting…"
    }
}

private struct RingView: View {
    let gauge: Report.Gauge

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.12), lineWidth: 6)
                Circle()
                    .trim(from: 0, to: gauge.fraction)
                    .stroke(gauge.level.color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.4), value: gauge.fraction)
                Text(gauge.text)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            .frame(width: 54, height: 54)
            Text(gauge.label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.label)
        }
        .help(gauge.detail)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(gauge.label): \(gauge.text). \(gauge.detail)")
    }
}

private struct FactView: View {
    let fact: Report.Fact

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: fact.symbol)
            Text(fact.text)
        }
        .font(.system(size: 11, weight: .medium))
        .lineLimit(1)
        .foregroundStyle(fact.level.isAlert ? fact.level.color : .label)
        .help(fact.detail)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(fact.detail)
    }
}

/// Where the widget will land when it's dropped.
struct LandingOutline: View {
    var body: some View {
        Frame.shape.strokeBorder(.white.opacity(0.8), lineWidth: 2)
    }
}

private extension Report.Gauge {
    static let placeholders = ["Temp", "CPU", "Memory", "Storage"].map {
        Report.Gauge(id: $0, label: $0, text: "–", fraction: 0, level: .unknown, detail: "Waiting for the server")
    }
}

private extension Report.Fact {
    var symbol: String {
        switch icon {
        case "container": return "shippingbox"
        case "disk": return "internaldrive"
        case "plug": return "powerplug"
        case "battery": return "battery.50percent"
        case "ethernet": return "cable.connector"
        case "wifi": return "wifi"
        case "network": return "network"
        default: return "circle"
        }
    }
}

private extension Color {
    /// The small text. The system's secondary color is too dim on dark glass.
    static let label = Color.primary.opacity(0.7)
}

private extension Report.Level {
    var isAlert: Bool { self == .warning || self == .critical }

    var color: Color {
        switch self {
        case .unknown: return .secondary
        case .normal: return .green
        case .warning: return .orange
        case .critical: return .red
        }
    }
}

/// "just now", "5 min ago", "3 h ago", "2 d ago".
private func timeAgo(_ date: Date) -> String {
    let minutes = Int(Date().timeIntervalSince(date)) / 60
    if minutes < 1 { return "just now" }
    if minutes < 60 { return "\(minutes) min ago" }
    if minutes < 24 * 60 { return "\(minutes / 60) h ago" }
    return "\(minutes / (24 * 60)) d ago"
}
