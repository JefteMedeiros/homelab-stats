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
                .fill(monitor.isOnline ? (monitor.health?.level ?? .unknown).color : Color.secondary)
                .frame(width: 8, height: 8)
            Text(monitor.name)
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            Text(monitor.isOnline ? (monitor.health?.uptime ?? "") : "Offline")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.label)
        }
        .lineLimit(1)
    }

    private var rings: some View {
        HStack(spacing: 0) {
            let metrics = monitor.health?.metrics ?? Metric.placeholders
            ForEach(metrics) { metric in
                if metric.id != metrics.first?.id { Spacer(minLength: 0) }
                RingView(metric: metric)
            }
        }
        .opacity(monitor.isOnline ? 1 : 0.4)
    }

    @ViewBuilder
    private var footer: some View {
        if monitor.isOnline, let facts = monitor.health?.facts {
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
    let metric: Metric

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.12), lineWidth: 6)
                Circle()
                    .trim(from: 0, to: metric.fraction)
                    .stroke(metric.level.color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.4), value: metric.fraction)
                Text(metric.text)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            .frame(width: 54, height: 54)
            Text(metric.id)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.label)
        }
        .help(metric.detail)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(metric.id): \(metric.text). \(metric.detail)")
    }
}

private struct FactView: View {
    let fact: Fact

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: fact.symbol)
            Text(fact.text)
        }
        .font(.system(size: 11, weight: .medium))
        .lineLimit(1)
        .foregroundStyle(fact.level > .normal ? fact.level.color : .label)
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

private extension Metric {
    static let placeholders = ["Temp", "CPU", "Memory", "Storage"].map {
        Metric($0, value: nil, unit: "", warning: 0, critical: 0, detail: "Waiting for the server")
    }
}

private extension Color {
    /// The small text. The system's secondary color is too dim on dark glass.
    static let label = Color.primary.opacity(0.7)
}

private extension Level {
    var color: Color {
        switch self {
        case .unknown: return .secondary
        case .normal: return .green
        case .warning: return .orange
        case .critical: return .red
        }
    }
}
