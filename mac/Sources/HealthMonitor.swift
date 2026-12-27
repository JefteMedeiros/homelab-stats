import Foundation
import SwiftUI

/// Reads the server's report on a loop and keeps the last one for when it's offline.
@MainActor
final class HealthMonitor: ObservableObject {
    @Published private(set) var report: Report?
    @Published private(set) var lastSeen = UserDefaults.standard.object(forKey: "lastSeen") as? Date
    @Published private(set) var errorMessage: String?

    static let interval: Duration = .seconds(5)
    /// One slow reading shouldn't flash "Offline", so wait for this long without a new report.
    private static let patience: TimeInterval = 15

    private let connection: ServerConnection
    private var loop: Task<Void, Never>?

    init(connection: ServerConnection) {
        self.connection = connection
    }

    var isOnline: Bool {
        guard report != nil, let lastSeen else { return false }
        return Date().timeIntervalSince(lastSeen) < Self.patience
    }

    var name: String { report?.hostname ?? connection.host }

    /// Starts the loop. Calling it again reads the server right away.
    func start() {
        loop?.cancel()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: HealthMonitor.interval)
            }
        }
    }

    private func refresh() async {
        do {
            let latest = try await connection.fetch()
            // The file stays there if the collector stops, so only a new report counts as a sign of life.
            if latest.collectedAt != report?.collectedAt {
                lastSeen = Date()
                UserDefaults.standard.set(lastSeen, forKey: "lastSeen")
            }
            report = latest
            errorMessage = isOnline ? nil : "The collector on the server has stopped"
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
