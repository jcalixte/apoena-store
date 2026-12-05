import Foundation

/// Where brew lives: $APOENA_STORE_BREW when set (and nothing else then, so a wrong value shows the
/// welcome screen instead of quietly finding another brew), else the two standard prefixes.
enum BrewLocator {
    static func locate(environment: [String: String] = ProcessInfo.processInfo.environment)
        -> URL?
    {
        let candidates: [String]
        if let forced = environment["APOENA_STORE_BREW"], !forced.isEmpty {
            candidates = [forced]
        } else {
            candidates = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
        }
        return candidates.lazy
            .filter { FileManager.default.isExecutableFile(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
            .first
    }

    static let installCommand =
        #"/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)""#
}

struct BrewResult: Sendable {
    let command: String
    let exitCode: Int32
    let stdout: Data
    let log: String

    var succeeded: Bool { exitCode == 0 }
}

/// Runs brew one command at a time: brew holds a lock, and two at once fail the second.
actor BrewRunner {
    let brew: URL
    private var tail: Task<Void, Never>?

    init(brew: URL) {
        self.brew = brew
    }

    /// `brew <arguments>`, its stdout kept whole (for JSON) and both streams sent line by line to
    /// `onLine`.
    func run(_ arguments: [String], onLine: (@Sendable (String) -> Void)? = nil) async
        -> BrewResult
    {
        let previous = tail
        let brew = self.brew
        let task = Task {
            await previous?.value
            return await Self.execute(brew: brew, arguments: arguments, onLine: onLine)
        }
        tail = Task { _ = await task.value }
        return await task.value
    }

    static func commandLine(_ arguments: [String]) -> String {
        (["brew"] + arguments).map { argument in
            argument.allSatisfy { $0.isLetter || $0.isNumber || "-_./=@:".contains($0) }
                ? argument : "'\(argument.replacingOccurrences(of: "'", with: #"'\''"#))'"
        }.joined(separator: " ")
    }

    private static func execute(
        brew: URL, arguments: [String], onLine: (@Sendable (String) -> Void)?
    ) async -> BrewResult {
        let command = commandLine(arguments)
        let process = Process()
        process.executableURL = brew
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice

        var environment = ProcessInfo.processInfo.environment
        let prefixBin = brew.deletingLastPathComponent().path
        environment["PATH"] = "\(prefixBin):/usr/bin:/bin:/usr/sbin:/sbin"
        environment["HOMEBREW_NO_AUTO_UPDATE"] = "1"
        environment["HOMEBREW_NO_ENV_HINTS"] = "1"
        environment["HOMEBREW_NO_COLOR"] = "1"
        environment["NONINTERACTIVE"] = "1"
        environment.removeValue(forKey: "APOENA_STORE_BREW")
        process.environment = environment

        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        let collector = Collector(onLine: onLine)

        output.fileHandleForReading.readabilityHandler = { handle in
            collector.append(handle.availableData, stdout: true)
        }
        errors.fileHandleForReading.readabilityHandler = { handle in
            collector.append(handle.availableData, stdout: false)
        }

        let exitCode: Int32 = await withCheckedContinuation { continuation in
            process.terminationHandler = { finished in
                continuation.resume(returning: finished.terminationStatus)
            }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                collector.note("Could not start brew: \(error.localizedDescription)")
                continuation.resume(returning: -1)
            }
        }

        output.fileHandleForReading.readabilityHandler = nil
        errors.fileHandleForReading.readabilityHandler = nil
        collector.append(output.fileHandleForReading.readDataToEndOfFile(), stdout: true)
        collector.append(errors.fileHandleForReading.readDataToEndOfFile(), stdout: false)
        collector.finish()

        return BrewResult(
            command: command, exitCode: exitCode, stdout: collector.stdout, log: collector.log)
    }
}

/// Buffers the two streams and cuts them into lines; the pipe handlers call it from their own
/// queues.
private final class Collector: @unchecked Sendable {
    private let lock = NSLock()
    private let onLine: (@Sendable (String) -> Void)?
    private var stdoutData = Data()
    private var partial: [Bool: Data] = [true: Data(), false: Data()]
    private var lines: [String] = []

    init(onLine: (@Sendable (String) -> Void)?) {
        self.onLine = onLine
    }

    var stdout: Data { lock.withLock { stdoutData } }
    var log: String { lock.withLock { lines.joined(separator: "\n") } }

    func append(_ data: Data, stdout isStdout: Bool) {
        guard !data.isEmpty else { return }
        let complete: [String] = lock.withLock {
            if isStdout { stdoutData.append(data) }
            var buffer = partial[isStdout]! + data
            var found: [String] = []
            while let newline = buffer.firstIndex(of: 0x0A) {
                let line = String(decoding: buffer[buffer.startIndex..<newline], as: UTF8.self)
                found.append(line)
                buffer = Data(buffer[buffer.index(after: newline)...])
            }
            partial[isStdout] = buffer
            lines.append(contentsOf: found)
            return found
        }
        for line in complete { onLine?(line) }
    }

    func note(_ line: String) {
        lock.withLock { lines.append(line) }
        onLine?(line)
    }

    func finish() {
        let rest: [String] = lock.withLock {
            let tails = [true, false].compactMap { key -> String? in
                guard let data = partial[key], !data.isEmpty else { return nil }
                partial[key] = Data()
                return String(decoding: data, as: UTF8.self)
            }
            lines.append(contentsOf: tails)
            return tails
        }
        for line in rest { onLine?(line) }
    }
}
