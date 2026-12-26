import Foundation
import SwiftUI

/// Reads the server on a loop and keeps the last good report for when it's offline.
@MainActor
final class HealthMonitor: ObservableObject {
    @Published private(set) var health: Health?
    @Published private(set) var lastSeen = UserDefaults.standard.object(forKey: "lastSeen") as? Date
    @Published private(set) var errorMessage: String?

    static let interval: Duration = .seconds(5)
    /// One slow reading shouldn't flash "Offline", so wait for this long without an answer.
    private static let patience: TimeInterval = 15

    private let connection: ServerConnection
    private var loop: Task<Void, Never>?

    init(connection: ServerConnection) {
        self.connection = connection
    }

    var isOnline: Bool {
        guard health != nil, let lastSeen else { return false }
        return Date().timeIntervalSince(lastSeen) < Self.patience
    }

    var name: String { health?.hostname ?? connection.host }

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
            health = try await connection.fetch()
            lastSeen = Date()
            UserDefaults.standard.set(lastSeen, forKey: "lastSeen")
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
