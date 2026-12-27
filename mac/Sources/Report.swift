import Foundation

/// The server's report, described in docs/report.md. The server decides every text and level.
struct Report: Decodable {
    struct Gauge: Decodable, Identifiable {
        let id, label, text: String
        let fraction: Double
        let level: Level
        let detail: String
    }

    struct Fact: Decodable, Identifiable {
        let id, icon, text: String
        let level: Level
        let detail: String
    }

    enum Level: String, Decodable {
        case unknown, normal, warning, critical
    }

    static let version = 1

    let collectedAt: Int
    let hostname: String
    let uptime: String
    let level: Level
    let gauges: [Gauge]
    let facts: [Fact]

    static func decode(_ data: Data) throws -> Report {
        struct Header: Decodable { let version: Int }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard try decoder.decode(Header.self, from: data).version == version else {
            throw Failure(errorDescription: "The server and this widget are on different versions")
        }
        return try decoder.decode(Report.self, from: data)
    }
}

struct Failure: LocalizedError {
    let errorDescription: String?
}
