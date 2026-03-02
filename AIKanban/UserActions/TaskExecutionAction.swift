import Foundation
import SwiftData

@MainActor
enum TaskExecutionAction {
    static let defaultController: AgentProcessControlling = AgentProcessController.shared

    @discardableResult
    static func start(
        taskID: UUID,
        in board: Board,
        modelContext: ModelContext
    ) throws -> Bool {
        try start(taskID: taskID, in: board, modelContext: modelContext, controller: defaultController)
    }

    @discardableResult
    static func sendFeedback(
        _ text: String,
        taskID: UUID,
        in board: Board,
        modelContext: ModelContext
    ) throws -> Bool {
        try sendFeedback(text, taskID: taskID, in: board, modelContext: modelContext, controller: defaultController)
    }

    @discardableResult
    static func respondToAgent(
        _ text: String,
        taskID: UUID,
        in board: Board,
        modelContext: ModelContext
    ) throws -> Bool {
        try respondToAgent(text, taskID: taskID, in: board, modelContext: modelContext, controller: defaultController)
    }

    @discardableResult
    static func requestChanges(
        _ text: String?,
        taskID: UUID,
        in board: Board,
        modelContext: ModelContext
    ) throws -> Bool {
        try requestChanges(text, taskID: taskID, in: board, modelContext: modelContext, controller: defaultController)
    }

    @discardableResult
    static func start(
        taskID: UUID,
        in board: Board,
        modelContext: ModelContext,
        controller: AgentProcessControlling
    ) throws -> Bool {
        guard let task = findTask(taskID: taskID, in: board) else { return false }
        let started = try TaskItem.start(task, modelContext: modelContext)
        guard started else { return false }

        launchRun(
            task: task,
            board: board,
            prompt: makePrompt(for: task, userInput: nil),
            sessionID: nil,
            modelContext: modelContext,
            controller: controller
        )

        return true
    }

    @discardableResult
    static func sendFeedback(
        _ text: String,
        taskID: UUID,
        in board: Board,
        modelContext: ModelContext,
        controller: AgentProcessControlling
    ) throws -> Bool {
        guard let task = findTask(taskID: taskID, in: board) else { return false }
        let sent = try TaskItem.sendFeedback(text, for: task, modelContext: modelContext)
        guard sent else { return false }

        guard let sessionID = task.sessionId, !sessionID.isEmpty else {
            try TaskItem.markSessionMissingOrInvalid(for: task, modelContext: modelContext)
            return false
        }

        launchRun(
            task: task,
            board: board,
            prompt: makePrompt(for: task, userInput: text),
            sessionID: sessionID,
            modelContext: modelContext,
            controller: controller
        )

        return true
    }

    @discardableResult
    static func respondToAgent(
        _ text: String,
        taskID: UUID,
        in board: Board,
        modelContext: ModelContext,
        controller: AgentProcessControlling
    ) throws -> Bool {
        guard let task = findTask(taskID: taskID, in: board) else { return false }
        let sent = try TaskItem.respondToAgent(text, for: task, modelContext: modelContext)
        guard sent else { return false }

        guard let sessionID = task.sessionId, !sessionID.isEmpty else {
            try TaskItem.markSessionMissingOrInvalid(for: task, modelContext: modelContext)
            return false
        }

        launchRun(
            task: task,
            board: board,
            prompt: makePrompt(for: task, userInput: text),
            sessionID: sessionID,
            modelContext: modelContext,
            controller: controller
        )

        return true
    }

    @discardableResult
    static func requestChanges(
        _ text: String?,
        taskID: UUID,
        in board: Board,
        modelContext: ModelContext,
        controller: AgentProcessControlling
    ) throws -> Bool {
        guard let task = findTask(taskID: taskID, in: board) else { return false }

        guard let sessionID = task.sessionId, !sessionID.isEmpty else {
            try TaskItem.markSessionMissingOrInvalid(for: task, modelContext: modelContext)
            return false
        }

        let requested = try TaskItem.requestChanges(text, for: task, modelContext: modelContext)
        guard requested else { return false }

        launchRun(
            task: task,
            board: board,
            prompt: makePrompt(for: task, userInput: text),
            sessionID: sessionID,
            modelContext: modelContext,
            controller: controller
        )

        return true
    }

    private static func launchRun(
        task: TaskItem,
        board: Board,
        prompt: String,
        sessionID: String?,
        modelContext: ModelContext,
        controller: AgentProcessControlling
    ) {
        let taskID = task.id
        let request = AgentRunRequest(
            taskID: taskID,
            boardBookmark: board.folderBookmark,
            prompt: prompt,
            sessionID: sessionID
        )

        Task {
            do {
                let launched = try await controller.startRun(request: request) { event in
                    Task { @MainActor in
                        do {
                            try handleControllerEvent(
                                event,
                                taskID: taskID,
                                in: board,
                                modelContext: modelContext
                            )
                        } catch {
                            NSLog(
                                "AIKanban Agent error: Failed handling agent event for task %@: %@",
                                taskID.uuidString,
                                error.localizedDescription
                            )
                            if let latestTask = findTask(taskID: taskID, in: board) {
                                try? TaskItem.markAgentRunFailed(
                                    "Failed handling agent event: \(error.localizedDescription)",
                                    for: latestTask,
                                    modelContext: modelContext
                                )
                            }
                        }
                    }
                }

                if !launched, let latestTask = findTask(taskID: taskID, in: board) {
                    NSLog(
                        "AIKanban Agent error: Duplicate run start rejected for task %@",
                        taskID.uuidString
                    )
                    try TaskItem.markAgentRunFailed(
                        "Agent run is already active for this task.",
                        for: latestTask,
                        modelContext: modelContext
                    )
                }
            } catch {
                NSLog(
                    "AIKanban Agent error: Unable to start run for task %@: %@",
                    taskID.uuidString,
                    error.localizedDescription
                )
                if let latestTask = findTask(taskID: taskID, in: board) {
                    try? TaskItem.markAgentRunFailed(
                        "Unable to start agent run: \(error.localizedDescription)",
                        for: latestTask,
                        modelContext: modelContext
                    )
                }
            }
        }
    }

    private static func handleControllerEvent(
        _ event: AgentControllerEvent,
        taskID: UUID,
        in board: Board,
        modelContext: ModelContext
    ) throws {
        guard let task = findTask(taskID: taskID, in: board) else { return }

        switch event {
        case .processStarted(let pid):
            try TaskItem.setProcessIdentifier(pid, for: task, modelContext: modelContext)

        case .agentEvent(let agentEvent):
            _ = try TaskItem.applyAgentEvent(agentEvent, to: task, modelContext: modelContext)

        case .systemLog(let message):
            _ = try LogEntry.append(to: task, role: .system, text: message, modelContext: modelContext)

        case .processExited(let exitCode, let hadTerminalEvent):
            try TaskItem.clearProcessIdentifier(for: task, modelContext: modelContext)

            guard task.status == .inProgress else { return }

            if exitCode != 0 {
                NSLog(
                    "AIKanban Agent error: Process exited with code %d for task %@",
                    exitCode,
                    taskID.uuidString
                )
                try TaskItem.markAgentRunFailed(
                    "Agent process exited with code \(exitCode).",
                    for: task,
                    modelContext: modelContext
                )
            } else if !hadTerminalEvent {
                NSLog(
                    "AIKanban Agent error: Process exited without terminal event for task %@",
                    taskID.uuidString
                )
                try TaskItem.markAgentRunFailed(
                    "Agent exited without terminal event.",
                    for: task,
                    modelContext: modelContext
                )
            }
        }
    }

    private static func findTask(taskID: UUID, in board: Board) -> TaskItem? {
        board.tasks.first(where: { $0.id == taskID })
    }

    private static func makePrompt(for task: TaskItem, userInput: String?) -> String {
        let normalizedInput = userInput?.trimmingCharacters(in: .whitespacesAndNewlines)

        let continuationLine: String
        if let normalizedInput, !normalizedInput.isEmpty {
            continuationLine = "User input: \(normalizedInput)"
        } else {
            continuationLine = "User input: none"
        }

        return """
You are the AI Kanban agent.
Respond using strict JSONL only. Emit one compact JSON object per line and no other text.
Allowed schema:
{"kind":"log","message":"..."}
{"kind":"needsFeedback","message":"..."}
{"kind":"needsReview","message":"..."}
{"kind":"failed","message":"..."}
{"kind":"session","sessionId":"..."}
{"kind":"attachments","paths":["relative/path"]}

Rules:
- Always emit at least one terminal event: needsFeedback, needsReview, or failed.
- Emit session with sessionId when a new session is created.
- Keep attachments paths relative.
- Keep messages concise and plain text.

Task title: \(task.title)
Task details: \(task.details)
\(continuationLine)
"""
    }
}
