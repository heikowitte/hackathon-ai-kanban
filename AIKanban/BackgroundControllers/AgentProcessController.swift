import Foundation

enum AgentControllerEvent: Sendable {
    case processStarted(pid: Int32)
    case agentEvent(AgentEvent)
    case systemLog(String)
    case processExited(exitCode: Int32, hadTerminalEvent: Bool)
}

struct AgentRunRequest: Sendable {
    let taskID: UUID
    let boardBookmark: Data
    let prompt: String
    let sessionID: String?
}

protocol AgentProcessControlling {
    func startRun(
        request: AgentRunRequest,
        eventHandler: @escaping (AgentControllerEvent) -> Void
    ) async throws -> Bool
}

actor AgentProcessController: AgentProcessControlling {
    static let shared = AgentProcessController()

    private let codexExecutablePath = "/opt/homebrew/bin/codex"
    private let runner: AgentProcessRunning
    private var activeRuns: [UUID: ActiveRun] = [:]

    nonisolated init(runner: AgentProcessRunning = CodexProcessRunner()) {
        self.runner = runner
    }

    func startRun(
        request: AgentRunRequest,
        eventHandler: @escaping (AgentControllerEvent) -> Void
    ) async throws -> Bool {
        guard activeRuns[request.taskID] == nil else {
            return false
        }

        var isStale = false
        let folderURL = try URL(
            resolvingBookmarkData: request.boardBookmark,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )

        if isStale {
            throw AgentProcessControllerError.staleBookmark
        }

        guard folderURL.startAccessingSecurityScopedResource() else {
            throw AgentProcessControllerError.cannotAccessBoardFolder
        }

        let arguments = buildArguments(request: request, boardFolderURL: folderURL)
        let queue = DispatchQueue(label: "agent-process-\(request.taskID.uuidString)")

        var mapper = CodexJSONEventMapper()
        var hadTerminalEvent = false

        do {
            let process = try runner.start(
                executablePath: codexExecutablePath,
                arguments: arguments,
                currentDirectoryURL: folderURL,
                onStart: { pid in
                    eventHandler(.processStarted(pid: pid))
                },
                onStdoutLine: { line in
                    queue.async {
                        NSLog("AIKanban Agent raw stdout: %@", line)
                        let mapping = mapper.consumeCodexEnvelopeLine(line)

                        if let sessionID = mapping.sessionID {
                            let sessionEvent = AgentEvent(
                                kind: .session,
                                rawKind: AgentEventKind.session.rawValue,
                                message: nil,
                                sessionId: sessionID,
                                paths: nil
                            )
                            eventHandler(.agentEvent(sessionEvent))
                        }

                        for event in mapping.events {
                            if event.kind == .needsFeedback || event.kind == .needsReview || event.kind == .failed {
                                hadTerminalEvent = true
                            }
                            eventHandler(.agentEvent(event))
                        }

                        for invalidLine in mapping.invalidEventLines {
                            NSLog("AIKanban Agent error: Invalid agent event line: %@", invalidLine)
                            eventHandler(.systemLog("Invalid agent event line: \(invalidLine)"))
                        }
                    }
                },
                onStderrLine: { line in
                    let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return }
                    queue.async {
                        NSLog("AIKanban Agent raw stderr: %@", text)
                        eventHandler(.systemLog("Agent stderr: \(text)"))
                    }
                },
                onExit: { exitCode in
                    queue.async {
                        let remaining = mapper.flushPendingEvents()

                        for event in remaining.events {
                            if event.kind == .needsFeedback || event.kind == .needsReview || event.kind == .failed {
                                hadTerminalEvent = true
                            }
                            eventHandler(.agentEvent(event))
                        }

                        for invalidLine in remaining.invalidEventLines {
                            NSLog("AIKanban Agent error: Invalid agent event line: %@", invalidLine)
                            eventHandler(.systemLog("Invalid agent event line: \(invalidLine)"))
                        }

                        eventHandler(.processExited(exitCode: exitCode, hadTerminalEvent: hadTerminalEvent))

                        Task { [taskID = request.taskID] in
                            await self.finishRun(taskID: taskID)
                        }
                    }
                }
            )

            activeRuns[request.taskID] = ActiveRun(
                process: process,
                stopAccessing: {
                    folderURL.stopAccessingSecurityScopedResource()
                }
            )

            return true
        } catch {
            folderURL.stopAccessingSecurityScopedResource()
            throw error
        }
    }

    private func buildArguments(request: AgentRunRequest, boardFolderURL: URL) -> [String] {
        if let sessionID = request.sessionID, !sessionID.isEmpty {
            return [
                "exec",
                "--sandbox",
                "workspace-write",
                "resume",
                "--json",
                "--skip-git-repo-check",
                "-C",
                boardFolderURL.path(percentEncoded: false),
                sessionID,
                request.prompt,
            ]
        }

        return [
            "exec",
            "--sandbox",
            "workspace-write",
            "--json",
            "--skip-git-repo-check",
            "-C",
            boardFolderURL.path(percentEncoded: false),
            request.prompt,
        ]
    }

    private func finishRun(taskID: UUID) {
        guard let run = activeRuns.removeValue(forKey: taskID) else { return }
        run.stopAccessing()
    }
}

private struct ActiveRun {
    let process: Process
    let stopAccessing: @Sendable () -> Void
}

enum AgentProcessControllerError: LocalizedError {
    case staleBookmark
    case cannotAccessBoardFolder

    var errorDescription: String? {
        switch self {
        case .staleBookmark:
            "Board folder bookmark is stale. Re-select the board folder."
        case .cannotAccessBoardFolder:
            "Unable to access the board folder."
        }
    }
}
