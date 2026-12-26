import Foundation

/// Runs collect.py on the server through the Mac's own `ssh`, so it uses the
/// keys, the ~/.ssh/config and the Tailscale names that already work in Terminal.
struct ServerConnection {
    struct Failure: LocalizedError {
        let errorDescription: String?
    }

    let host: String
    let script: URL
    var ssh = URL(fileURLWithPath: "/usr/bin/ssh")
    var timeout: TimeInterval = 20

    func fetch() async throws -> Health {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(with: Result { try fetchBlocking() })
            }
        }
    }

    private var options: [String] {
        let options = [
            "BatchMode=yes",  // Fail instead of waiting for a password nobody can type.
            "ConnectTimeout=6",
            // Keep one connection open between readings instead of signing in every time.
            "ControlMaster=auto", "ControlPath=~/.ssh/hw-%C", "ControlPersist=60",
            // Notice within seconds that the connection died, such as after the Mac sleeps.
            "ServerAliveInterval=4", "ServerAliveCountMax=2",
        ]
        return options.flatMap { ["-o", $0] }
    }

    private func closeSharedConnection() {
        let process = Process()
        process.executableURL = ssh
        process.arguments = options + ["-O", "exit", "--", host]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }

    private func fetchBlocking() throws -> Health {
        let process = Process()
        let output = Pipe(), errors = Pipe()
        process.executableURL = ssh
        process.arguments = ["-T"] + options + ["--", host, "python3 -"]
        process.standardInput = try FileHandle(forReadingFrom: script)
        process.standardOutput = output
        process.standardError = errors
        try process.run()

        // ssh notices a dead connection, but not a script stuck on something like a failing disk.
        let deadline = Date().addingTimeInterval(timeout)
        let watchdog = DispatchWorkItem {
            process.terminate()
            // The shared connection can hold the output open, so close that too.
            closeSharedConnection()
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: watchdog)
        defer { watchdog.cancel() }

        // One after the other is safe, because ssh's errors never fill a pipe.
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let errorData = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard Date() < deadline else {
            throw Failure(errorDescription: "The server took too long to answer")
        }
        guard process.terminationStatus == 0 else {
            let lastLine = String(decoding: errorData, as: UTF8.self)
                .split(whereSeparator: \.isNewline).last.map(String.init)
            throw Failure(errorDescription: lastLine ?? "ssh stopped with status \(process.terminationStatus)")
        }
        do {
            return try Health.decode(data)
        } catch {
            throw Failure(errorDescription: "The server sent a report this widget can't read")
        }
    }
}
