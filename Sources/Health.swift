import Foundation

/// One report from server/collect.py. Every metric is optional, because the
/// script sends null for whatever it couldn't read.
struct Health: Decodable {
    struct Memory: Decodable { let usedPercent: Double; let usedBytes, totalBytes: Int64 }
    struct Volume: Decodable { let mount: String; let usedPercent: Double; let freeBytes: Int64 }
    struct Container: Decodable { let name, state: String; let unhealthy: Bool }
    struct Disk: Decodable { let disk: String; let passed: Bool?; let wearPercent: Double? }
    struct Power: Decodable { let onAc: Bool?; let batteryPercent: Int? }
    struct Network: Decodable { let interface: String; let wifi: Bool }

    let hostname: String
    let uptimeSeconds: Int?
    let cpuCelsius: Double?
    let cpuPercent: Double?
    let memory: Memory?
    let storage: [Volume]?
    let containers: [Container]?
    let diskHealth: [Disk]?
    let power: Power?
    let network: Network?
    let problems: [String: String]

    static func decode(_ data: Data) throws -> Health {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(Health.self, from: data)
    }
}
