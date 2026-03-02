import Foundation
import SwiftData

extension TaskItem {
    @MainActor
    static func create(
        title: String,
        details: String,
        board: Board,
        modelContext: ModelContext
    ) throws -> TaskItem {
        let now = Date()
        let task = TaskItem(
            title: title,
            details: details,
            status: .todo,
            createdAt: now,
            updatedAt: now,
            board: board
        )
        modelContext.insert(task)
        try modelContext.save()
        return task
    }

    @MainActor
    static func cloneInstructions(
        from task: TaskItem,
        in board: Board,
        modelContext: ModelContext
    ) throws -> TaskItem {
        let existingTitles = board.tasks.map(\.title)
        let clonedTitle = nextClonedTitle(for: task.title, existingTitles: existingTitles)
        return try create(
            title: clonedTitle,
            details: task.details,
            board: board,
            modelContext: modelContext
        )
    }

    @MainActor
    static func delete(
        _ task: TaskItem,
        modelContext: ModelContext
    ) throws {
        modelContext.delete(task)
        try modelContext.save()
    }

    @MainActor
    static func start(
        _ task: TaskItem,
        modelContext: ModelContext
    ) throws -> Bool {
        guard task.status == .todo else { return false }
        task.status = .inProgress
        task.updatedAt = Date()
        try modelContext.save()
        return true
    }

    @MainActor
    static func updateDetails(
        _ details: String,
        for task: TaskItem,
        modelContext: ModelContext
    ) throws -> Bool {
        guard task.status == .todo else { return false }
        let trimmedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedDetails.isEmpty else { return false }
        guard task.details != trimmedDetails else { return false }
        task.details = trimmedDetails
        task.updatedAt = Date()
        try modelContext.save()
        return true
    }

    @MainActor
    static func updateDraft(
        title: String,
        details: String,
        for task: TaskItem,
        modelContext: ModelContext
    ) throws -> Bool {
        guard task.status == .todo else { return false }

        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty, !trimmedDetails.isEmpty else { return false }

        let hasTitleChange = task.title != trimmedTitle
        let hasDetailsChange = task.details != trimmedDetails
        guard hasTitleChange || hasDetailsChange else { return false }

        task.title = trimmedTitle
        task.details = trimmedDetails
        task.updatedAt = Date()
        try modelContext.save()
        return true
    }

    @MainActor
    static func sendFeedback(
        _ feedback: String,
        for task: TaskItem,
        modelContext: ModelContext
    ) throws -> Bool {
        guard task.status == .needsFeedback else { return false }
        guard task.sessionId?.isEmpty == false else {
            try markSessionMissingOrInvalid(for: task, modelContext: modelContext)
            return false
        }

        _ = try LogEntry.append(to: task, role: .user, text: feedback, modelContext: modelContext)
        task.status = .inProgress
        task.updatedAt = Date()
        try modelContext.save()
        return true
    }

    @MainActor
    static func respondToAgent(
        _ response: String,
        for task: TaskItem,
        modelContext: ModelContext
    ) throws -> Bool {
        guard task.status == .inProgress || task.status == .needsFeedback else { return false }
        guard task.processIdentifier == nil else { return false }

        let trimmedResponse = response.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedResponse.isEmpty else { return false }

        guard task.sessionId?.isEmpty == false else {
            try markSessionMissingOrInvalid(for: task, modelContext: modelContext)
            return false
        }

        _ = try LogEntry.append(to: task, role: .user, text: trimmedResponse, modelContext: modelContext)
        task.status = .inProgress
        task.updatedAt = Date()
        try modelContext.save()
        return true
    }

    @MainActor
    static func approve(
        _ task: TaskItem,
        modelContext: ModelContext
    ) throws -> Bool {
        guard task.status == .needsReview else { return false }
        task.status = .done
        task.sessionState = .finished
        task.updatedAt = Date()
        try modelContext.save()
        return true
    }

    @MainActor
    static func requestChanges(
        _ message: String?,
        for task: TaskItem,
        modelContext: ModelContext
    ) throws -> Bool {
        guard task.status == .needsReview else { return false }
        if let message, !message.isEmpty {
            _ = try LogEntry.append(to: task, role: .user, text: message, modelContext: modelContext)
        }
        task.status = .inProgress
        task.updatedAt = Date()
        try modelContext.save()
        return true
    }

    @MainActor
    static func restart(
        _ task: TaskItem,
        modelContext: ModelContext
    ) throws {
        task.sessionId = nil
        task.sessionState = .none
        task.processIdentifier = nil
        task.lastAgentMessage = nil
        task.lastAgentEventAt = nil
        task.status = .todo
        task.updatedAt = Date()
        try modelContext.save()
    }

    @MainActor
    static func applyAgentEvent(
        _ event: AgentEvent,
        to task: TaskItem,
        modelContext: ModelContext
    ) throws -> Bool {
        var didChange = false
        let now = Date()

        switch event.kind {
        case .log:
            if let message = event.message, !message.isEmpty {
                try appendLogWithoutSaving(to: task, role: .agent, text: message, modelContext: modelContext)
                didChange = true
            }

        case .session:
            if let sessionId = event.sessionId, !sessionId.isEmpty {
                task.sessionId = sessionId
                task.sessionState = .active
                didChange = true
            }

        case .needsFeedback:
            guard task.status == .inProgress || task.status == .needsFeedback else { return false }
            if task.status == .inProgress {
                task.status = .needsFeedback
            }
            if let message = event.message, !message.isEmpty {
                task.lastAgentMessage = mergedAgentMessage(existing: task.lastAgentMessage, newMessage: message)
                try appendLogWithoutSaving(to: task, role: .agent, text: message, modelContext: modelContext)
            }
            didChange = true

        case .needsReview:
            guard task.status == .inProgress else { return false }
            task.status = .needsReview
            task.lastAgentMessage = event.message
            if let message = event.message, !message.isEmpty {
                try appendLogWithoutSaving(to: task, role: .agent, text: message, modelContext: modelContext)
            }
            didChange = true

        case .failed:
            guard task.status == .inProgress else { return false }
            task.status = .needsFeedback
            task.lastAgentMessage = event.message
            task.sessionState = .errored
            if let message = event.message, !message.isEmpty {
                try appendLogWithoutSaving(to: task, role: .agent, text: message, modelContext: modelContext)
            }
            didChange = true

        case .attachments:
            let paths = event.paths ?? []
            if !paths.isEmpty {
                let text = "Attachments: \(paths.joined(separator: ", "))"
                try appendLogWithoutSaving(to: task, role: .system, text: text, modelContext: modelContext)
                didChange = true
            }

        case .unknown:
            try appendLogWithoutSaving(
                to: task,
                role: .system,
                text: "Unknown agent event kind: \(event.rawKind)",
                modelContext: modelContext
            )
            didChange = true
        }

        guard didChange else { return false }
        task.updatedAt = now
        task.lastAgentEventAt = now
        try modelContext.save()
        return true
    }

    @MainActor
    static func markSessionMissingOrInvalid(
        for task: TaskItem,
        modelContext: ModelContext
    ) throws {
        task.status = .needsFeedback
        task.lastAgentMessage = "Session missing/invalid. Restart task."
        task.updatedAt = Date()
        task.lastAgentEventAt = Date()
        try appendLogWithoutSaving(
            to: task,
            role: .system,
            text: "Session missing/invalid. Restart task.",
            modelContext: modelContext
        )
        try modelContext.save()
    }

    @MainActor
    static func setProcessIdentifier(
        _ processIdentifier: Int32,
        for task: TaskItem,
        modelContext: ModelContext
    ) throws {
        task.processIdentifier = processIdentifier
        task.updatedAt = Date()
        try modelContext.save()
    }

    @MainActor
    static func clearProcessIdentifier(
        for task: TaskItem,
        modelContext: ModelContext
    ) throws {
        task.processIdentifier = nil
        task.updatedAt = Date()
        try modelContext.save()
    }

    @MainActor
    static func markAgentRunFailed(
        _ message: String,
        for task: TaskItem,
        modelContext: ModelContext
    ) throws {
        task.status = .needsFeedback
        task.sessionState = .errored
        task.lastAgentMessage = message
        task.lastAgentEventAt = Date()
        task.processIdentifier = nil
        task.updatedAt = Date()

        try appendLogWithoutSaving(
            to: task,
            role: .system,
            text: message,
            modelContext: modelContext
        )

        try modelContext.save()
    }

    @MainActor
    private static func appendLogWithoutSaving(
        to task: TaskItem,
        role: LogRole,
        text: String,
        modelContext: ModelContext
    ) throws {
        let entry = LogEntry(timestamp: Date(), role: role, text: text, task: task)
        modelContext.insert(entry)
    }

    private static func mergedAgentMessage(existing: String?, newMessage: String) -> String {
        let normalizedNew = newMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedNew.isEmpty else {
            return existing ?? ""
        }

        let normalizedExisting = existing?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !normalizedExisting.isEmpty else {
            return normalizedNew
        }

        if normalizedExisting.contains(normalizedNew) {
            return normalizedExisting
        }

        if normalizedNew.contains(normalizedExisting) {
            return normalizedNew
        }

        return "\(normalizedExisting)\n\(normalizedNew)"
    }

    private static func nextClonedTitle(for originalTitle: String, existingTitles: [String]) -> String {
        let trimmedOriginal = originalTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedOriginal.isEmpty else { return "Task 2" }

        let baseTitle = baseCloneTitle(from: trimmedOriginal)
        let pattern = #"^"# + NSRegularExpression.escapedPattern(for: baseTitle) + #"\s+(\d+)$"#
        let regex = try? NSRegularExpression(pattern: pattern)

        var highestSuffix = existingTitles.contains(baseTitle) ? 1 : 0

        for title in existingTitles {
            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let regex else { continue }
            let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
            guard let match = regex.firstMatch(in: trimmed, options: [], range: range),
                  match.numberOfRanges > 1,
                  let suffixRange = Range(match.range(at: 1), in: trimmed),
                  let suffix = Int(trimmed[suffixRange]) else {
                continue
            }
            highestSuffix = max(highestSuffix, suffix)
        }

        return "\(baseTitle) \(max(highestSuffix + 1, 2))"
    }

    private static func baseCloneTitle(from title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^(.*?)(?:\s+(\d+))$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return trimmed }
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        guard let match = regex.firstMatch(in: trimmed, options: [], range: range),
              match.numberOfRanges > 1,
              let baseRange = Range(match.range(at: 1), in: trimmed) else {
            return trimmed
        }

        let base = String(trimmed[baseRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        return base.isEmpty ? trimmed : base
    }
}
