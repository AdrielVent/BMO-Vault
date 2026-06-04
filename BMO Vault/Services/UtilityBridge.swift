import Foundation

enum UtilityBridgeError: LocalizedError, Sendable {
    case localProvisioningOnly
    case invalidExecutablePath(String)
    case executableNotFound(String)
    case remoteArgumentDenied
    case launchFailed(String)
    case failedExit(status: Int32, output: String, errorOutput: String)

    var errorDescription: String? {
        switch self {
        case .localProvisioningOnly:
            return "Local Provisioning Only: terminal utilities are unavailable on physical iPhone builds."
        case .invalidExecutablePath(let path):
            return "\(path) is not a valid absolute executable path."
        case .executableNotFound(let path):
            return "No executable metadata resolver was found at \(path)."
        case .remoteArgumentDenied:
            return "Remote URLs are saved as Open Online bookmarks only. Terminal utilities can resolve local metadata only."
        case .launchFailed(let message):
            return message
        case .failedExit(let status, _, let errorOutput):
            let detail = errorOutput.trimmingCharacters(in: .whitespacesAndNewlines)
            return detail.isEmpty
                ? "The metadata resolver exited with status \(status)."
                : "The metadata resolver exited with status \(status): \(detail)"
        }
    }
}

#if os(macOS)
struct UtilityBridge {
    private init() {}

    static func runLocalTool(cmd: String, args: [String]) async throws -> String {
        try validate(cmd: cmd, args: args)

        return try await Task.detached(priority: .utility) {
            try runProcess(cmd: cmd, args: args)
        }.value
    }

    private static func validate(cmd: String, args: [String]) throws {
        let executableURL = URL(fileURLWithPath: cmd)

        guard executableURL.isFileURL,
              executableURL.path == cmd,
              cmd.hasPrefix("/") else {
            throw UtilityBridgeError.invalidExecutablePath(cmd)
        }

        let containsRemoteURL = args.contains { value in
            guard let scheme = URLComponents(string: value)?.scheme?.lowercased() else {
                return false
            }

            return scheme == "http" || scheme == "https"
        }

        // COMPLIANCE: URL bookmarks only. No downloading, extracting,
        // transcoding, or caching of remote media through terminal utilities.
        if containsRemoteURL {
            throw UtilityBridgeError.remoteArgumentDenied
        }
    }

    private static func runProcess(cmd: String, args: [String]) throws -> String {
        guard FileManager.default.isExecutableFile(atPath: cmd) else {
            throw UtilityBridgeError.executableNotFound(cmd)
        }

        let process = Process()
        let outputPipe = Pipe()
        let errorPipe = Pipe()
        let outputBuffer = LockedDataBuffer()
        let errorBuffer = LockedDataBuffer()

        process.executableURL = URL(fileURLWithPath: cmd)
        process.arguments = args
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        let outputReadHandle = outputPipe.fileHandleForReading
        let errorReadHandle = errorPipe.fileHandleForReading

        outputReadHandle.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            outputBuffer.append(data)
        }

        errorReadHandle.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            errorBuffer.append(data)
        }

        defer {
            outputReadHandle.readabilityHandler = nil
            errorReadHandle.readabilityHandler = nil
            try? outputReadHandle.close()
            try? errorReadHandle.close()
        }

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            throw UtilityBridgeError.launchFailed(error.localizedDescription)
        }

        outputBuffer.append(outputReadHandle.readDataToEndOfFile())
        errorBuffer.append(errorReadHandle.readDataToEndOfFile())

        let output = String(data: outputBuffer.snapshot(), encoding: .utf8) ?? ""
        let errorOutput = String(data: errorBuffer.snapshot(), encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            throw UtilityBridgeError.failedExit(
                status: process.terminationStatus,
                output: output,
                errorOutput: errorOutput
            )
        }

        return [output, errorOutput]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private final class LockedDataBuffer: @unchecked Sendable {
        private let lock = NSLock()
        private var data = Data()

        func append(_ newData: Data) {
            guard !newData.isEmpty else { return }
            lock.lock()
            data.append(newData)
            lock.unlock()
        }

        func snapshot() -> Data {
            lock.lock()
            defer { lock.unlock() }
            return data
        }
    }
}
#elseif targetEnvironment(simulator)
struct UtilityBridge {
    private init() {}

    static func runLocalTool(cmd: String, args: [String]) async throws -> String {
        _ = cmd
        _ = args
        throw UtilityBridgeError.localProvisioningOnly
    }
}
#else
struct UtilityBridge {
    private init() {}

    static func runLocalTool(cmd: String, args: [String]) async throws -> String {
        _ = cmd
        _ = args
        throw UtilityBridgeError.localProvisioningOnly
    }
}
#endif
