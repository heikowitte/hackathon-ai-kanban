import Foundation

protocol AgentProcessRunning {
    nonisolated func start(
        executablePath: String,
        arguments: [String],
        currentDirectoryURL: URL?,
        onStart: @escaping (Int32) -> Void,
        onStdoutLine: @escaping (String) -> Void,
        onStderrLine: @escaping (String) -> Void,
        onExit: @escaping (Int32) -> Void
    ) throws -> Process
}

final class CodexProcessRunner: AgentProcessRunning {
    nonisolated init() {}

    nonisolated func start(
        executablePath: String,
        arguments: [String],
        currentDirectoryURL: URL?,
        onStart: @escaping (Int32) -> Void,
        onStdoutLine: @escaping (String) -> Void,
        onStderrLine: @escaping (String) -> Void,
        onExit: @escaping (Int32) -> Void
    ) throws -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments
        process.currentDirectoryURL = currentDirectoryURL

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        let stdoutReader = StreamLineReader(onLine: onStdoutLine)
        let stderrReader = StreamLineReader(onLine: onStderrLine)

        stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty {
                stdoutReader.finish()
                handle.readabilityHandler = nil
                return
            }
            stdoutReader.append(data)
        }

        stderrPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty {
                stderrReader.finish()
                handle.readabilityHandler = nil
                return
            }
            stderrReader.append(data)
        }

        process.terminationHandler = { terminatedProcess in
            stdoutPipe.fileHandleForReading.readabilityHandler = nil
            stderrPipe.fileHandleForReading.readabilityHandler = nil
            stdoutReader.finish()
            stderrReader.finish()
            onExit(terminatedProcess.terminationStatus)
        }

        try process.run()
        onStart(process.processIdentifier)
        return process
    }
}

private final class StreamLineReader {
    private var buffer = Data()
    private let onLine: (String) -> Void

    nonisolated init(onLine: @escaping (String) -> Void) {
        self.onLine = onLine
    }

    nonisolated func append(_ data: Data) {
        guard !data.isEmpty else { return }
        buffer.append(data)

        while let newlineRange = buffer.firstRange(of: Data([0x0A])) {
            let lineData = buffer.subdata(in: 0..<newlineRange.lowerBound)
            buffer.removeSubrange(0..<newlineRange.upperBound)

            guard var line = String(data: lineData, encoding: .utf8) else { continue }
            if line.hasSuffix("\r") {
                line.removeLast()
            }
            onLine(line)
        }
    }

    nonisolated func finish() {
        guard !buffer.isEmpty else { return }
        guard var line = String(data: buffer, encoding: .utf8) else {
            buffer.removeAll(keepingCapacity: false)
            return
        }

        if line.hasSuffix("\r") {
            line.removeLast()
        }

        if !line.isEmpty {
            onLine(line)
        }

        buffer.removeAll(keepingCapacity: false)
    }
}
