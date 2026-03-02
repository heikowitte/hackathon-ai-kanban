//
//  AIKanbanTests.swift
//  AIKanbanTests
//
//  Created by Heiko Witte on 25.02.26.
//

import Foundation
import SwiftData
import Testing
@testable import AIKanban

struct AIKanbanTests {
    @MainActor
    @Test func modelCreationAndDefaults() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)

        let board = try Board.create(name: "Team Board", folderBookmark: Data([0x01]), modelContext: context)
        let task = try TaskItem.create(title: "Build parser", details: "Implement JSONL parser", board: board, modelContext: context)
        let log = try LogEntry.append(to: task, role: .user, text: "Started manually", modelContext: context)
        let fetchedBoards = try context.fetch(FetchDescriptor<Board>())
        let fetchedBoard = try #require(fetchedBoards.first)

        #expect(board.name == "Team Board")
        #expect(!board.folderBookmark.isEmpty)
        #expect(fetchedBoard.folderBookmark == Data([0x01]))
        #expect(task.status == .todo)
        #expect(task.sessionState == .none)
        #expect(task.createdAt <= task.updatedAt)
        #expect(log.task?.id == task.id)
    }

    @MainActor
    @Test func taskCreateStoresPromptInDetailsAndStartsInTodo() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Prompt Board", folderBookmark: Data([0x03]), modelContext: context)

        let task = try TaskItem.create(
            title: "Write release notes",
            details: "Generate release notes from commits and summarize key changes.",
            board: board,
            modelContext: context
        )

        #expect(task.title == "Write release notes")
        #expect(task.details == "Generate release notes from commits and summarize key changes.")
        #expect(task.status == .todo)
        #expect(task.board?.id == board.id)
    }

    @MainActor
    @Test func relationshipsAndCascadeDelete() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)

        let board = try Board.create(name: "Cascade", folderBookmark: Data([0xAA]), modelContext: context)
        let task = try TaskItem.create(title: "Task A", details: "Details", board: board, modelContext: context)
        _ = try LogEntry.append(to: task, role: .agent, text: "Agent log", modelContext: context)

        #expect(task.board?.id == board.id)
        #expect(board.tasks.count == 1)
        #expect(task.logs.count == 1)

        try Board.delete(board, modelContext: context)

        let taskCount = try context.fetchCount(FetchDescriptor<TaskItem>())
        let logCount = try context.fetchCount(FetchDescriptor<LogEntry>())
        #expect(taskCount == 0)
        #expect(logCount == 0)
    }

    @MainActor
    @Test func boardRenameTransitionsAndValidation() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)

        let board = try Board.create(name: "Original", folderBookmark: Data([0xAB]), modelContext: context)
        let renamed = try Board.rename(board, to: "Renamed", modelContext: context)
        #expect(renamed)
        #expect(board.name == "Renamed")

        let unchanged = try Board.rename(board, to: "Renamed", modelContext: context)
        #expect(!unchanged)
        #expect(board.name == "Renamed")

        let blank = try Board.rename(board, to: "   ", modelContext: context)
        #expect(!blank)
        #expect(board.name == "Renamed")
    }

    @MainActor
    @Test func boardFolderUpdateReplacesBookmark() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)

        let board = try Board.create(name: "Folder Board", folderBookmark: Data([0x01]), modelContext: context)
        try Board.updateFolder(board, to: Data([0x02, 0x03]), modelContext: context)

        #expect(board.folderBookmark == Data([0x02, 0x03]))
    }

    @MainActor
    @Test func duplicateBoardCopiesOnlyTodoTasks() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)

        let board = try Board.create(name: "Roadmap", folderBookmark: Data([0xBC]), modelContext: context)
        let todoTask = try TaskItem.create(title: "Plan milestones", details: "Define Q2 goals", board: board, modelContext: context)
        let doneTask = try TaskItem.create(title: "Kickoff", details: "Already done", board: board, modelContext: context)
        doneTask.status = .done
        try context.save()

        let duplicatedBoard = try Board.duplicateTodoTasks(from: board, modelContext: context)

        #expect(duplicatedBoard.id != board.id)
        #expect(duplicatedBoard.name == "Roadmap Copy")
        #expect(duplicatedBoard.folderBookmark == board.folderBookmark)
        #expect(duplicatedBoard.tasks.count == 1)
        #expect(duplicatedBoard.tasks.first?.title == todoTask.title)
        #expect(duplicatedBoard.tasks.first?.details == todoTask.details)
        #expect(duplicatedBoard.tasks.first?.status == .todo)
    }

    @MainActor
    @Test func duplicateBoardIncrementsCopySuffix() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)

        let board = try Board.create(name: "Roadmap", folderBookmark: Data([0xBD]), modelContext: context)
        _ = try Board.create(name: "Roadmap Copy", folderBookmark: Data([0xBE]), modelContext: context)

        let duplicatedBoard = try Board.duplicateTodoTasks(from: board, modelContext: context)
        #expect(duplicatedBoard.name == "Roadmap Copy 2")
    }

    @MainActor
    @Test func userTransitionsValidAndInvalid() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Transitions", folderBookmark: Data(), modelContext: context)
        let task = try TaskItem.create(title: "T1", details: "D1", board: board, modelContext: context)

        let started = try TaskItem.start(task, modelContext: context)
        #expect(started)
        #expect(task.status == .inProgress)
        let afterStart = task.updatedAt

        let startAgain = try TaskItem.start(task, modelContext: context)
        #expect(!startAgain)
        #expect(task.updatedAt == afterStart)

        task.status = .needsReview
        try context.save()
        let requested = try TaskItem.requestChanges("Please fix edge case", for: task, modelContext: context)
        #expect(requested)
        #expect(task.status == .inProgress)

        task.status = .needsReview
        try context.save()
        let approved = try TaskItem.approve(task, modelContext: context)
        #expect(approved)
        #expect(task.status == .done)
        #expect(task.sessionState == .finished)
    }

    @MainActor
    @Test func updateTaskDetailsOnlyAllowedInTodo() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Edit Details", folderBookmark: Data(), modelContext: context)
        let task = try TaskItem.create(title: "T-Edit", details: "Original details", board: board, modelContext: context)

        let updatedInTodo = try TaskItem.updateDetails("Updated details", for: task, modelContext: context)
        #expect(updatedInTodo)
        #expect(task.details == "Updated details")

        let noOp = try TaskItem.updateDetails("Updated details", for: task, modelContext: context)
        #expect(!noOp)
        #expect(task.details == "Updated details")

        let blank = try TaskItem.updateDetails("   ", for: task, modelContext: context)
        #expect(!blank)
        #expect(task.details == "Updated details")

        _ = try TaskItem.start(task, modelContext: context)
        let updatedInProgress = try TaskItem.updateDetails("Should fail", for: task, modelContext: context)
        #expect(!updatedInProgress)
        #expect(task.details == "Updated details")
    }

    @MainActor
    @Test func cloneInstructionsCreatesTodoTaskWithIncrementedTitle() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Clone", folderBookmark: Data(), modelContext: context)

        let original = try TaskItem.create(
            title: "Draft release notes",
            details: "Summarize commits and call out breaking changes.",
            board: board,
            modelContext: context
        )
        _ = try TaskItem.create(
            title: "Draft release notes 2",
            details: "Other",
            board: board,
            modelContext: context
        )

        let clone = try TaskItem.cloneInstructions(from: original, in: board, modelContext: context)

        #expect(clone.id != original.id)
        #expect(clone.title == "Draft release notes 3")
        #expect(clone.details == original.details)
        #expect(clone.status == .todo)
        #expect(clone.board?.id == board.id)
    }

    @MainActor
    @Test func deleteTaskRemovesTaskAndLogs() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Delete Task", folderBookmark: Data(), modelContext: context)
        let task = try TaskItem.create(title: "Investigate bug", details: "Repro and fix", board: board, modelContext: context)
        _ = try LogEntry.append(to: task, role: .agent, text: "Log", modelContext: context)

        try TaskItem.delete(task, modelContext: context)

        let taskCount = try context.fetchCount(FetchDescriptor<TaskItem>())
        let logCount = try context.fetchCount(FetchDescriptor<LogEntry>())
        #expect(taskCount == 0)
        #expect(logCount == 0)
    }

    @MainActor
    @Test func sendFeedbackRequiresSession() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Feedback", folderBookmark: Data(), modelContext: context)
        let task = try TaskItem.create(title: "T2", details: "D2", board: board, modelContext: context)
        task.status = .needsFeedback
        task.sessionId = nil
        try context.save()

        let sent = try TaskItem.sendFeedback("More context", for: task, modelContext: context)
        #expect(!sent)
        #expect(task.status == .needsFeedback)
        #expect(task.lastAgentMessage == "Session missing/invalid. Restart task.")
        #expect(task.logs.last?.role == .system)
    }

    @MainActor
    @Test func respondToAgentRequiresIdleInProgressTaskWithSession() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Respond", folderBookmark: Data(), modelContext: context)
        let task = try TaskItem.create(title: "T-Respond", details: "D", board: board, modelContext: context)
        task.status = .inProgress
        task.sessionId = "session-1"
        task.processIdentifier = 123
        try context.save()

        let blocked = try TaskItem.respondToAgent("Need answer", for: task, modelContext: context)
        #expect(!blocked)
        #expect(task.logs.isEmpty)

        task.processIdentifier = nil
        try context.save()
        let sent = try TaskItem.respondToAgent("Need answer", for: task, modelContext: context)
        #expect(sent)
        #expect(task.status == .inProgress)
        #expect(task.logs.last?.role == .user)
        #expect(task.logs.last?.text == "Need answer")
    }

    @MainActor
    @Test func kanbanDropAcceptanceRules() {
        #expect(KanbanDropAction.canDrop(from: .todo, to: .inProgress))
        #expect(KanbanDropAction.canDrop(from: .needsReview, to: .done))

        #expect(!KanbanDropAction.canDrop(from: .todo, to: .done))
        #expect(!KanbanDropAction.canDrop(from: .needsFeedback, to: .inProgress))
        #expect(!KanbanDropAction.canDrop(from: .inProgress, to: .needsReview))
    }

    @MainActor
    @Test func kanbanDropApplyTransitionsAndRejectsInvalid() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Kanban", folderBookmark: Data([0x02]), modelContext: context)

        let todoTask = try TaskItem.create(title: "Todo", details: "d", board: board, modelContext: context)
        let todoApplied = try KanbanDropAction.applyDrop(
            taskID: todoTask.id,
            to: .inProgress,
            in: board,
            modelContext: context
        )
        #expect(todoApplied)
        #expect(todoTask.status == .inProgress)

        let reviewTask = try TaskItem.create(title: "Review", details: "d", board: board, modelContext: context)
        reviewTask.status = .needsReview
        try context.save()

        let reviewApplied = try KanbanDropAction.applyDrop(
            taskID: reviewTask.id,
            to: .done,
            in: board,
            modelContext: context
        )
        #expect(reviewApplied)
        #expect(reviewTask.status == .done)
        #expect(reviewTask.sessionState == .finished)

        let invalidTask = try TaskItem.create(title: "Invalid", details: "d", board: board, modelContext: context)
        let invalidApplied = try KanbanDropAction.applyDrop(
            taskID: invalidTask.id,
            to: .done,
            in: board,
            modelContext: context
        )
        #expect(!invalidApplied)
        #expect(invalidTask.status == .todo)
    }

    @MainActor
    @Test func agentEventMapping() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Events", folderBookmark: Data(), modelContext: context)
        let task = try TaskItem.create(title: "T3", details: "D3", board: board, modelContext: context)
        _ = try TaskItem.start(task, modelContext: context)

        let sessionJSON = #"{"kind":"session","sessionId":"abc-123"}"#
        let sessionEvent = try JSONDecoder().decode(AgentEvent.self, from: Data(sessionJSON.utf8))
        let sessionApplied = try TaskItem.applyAgentEvent(sessionEvent, to: task, modelContext: context)
        #expect(sessionApplied)
        #expect(task.sessionId == "abc-123")
        #expect(task.sessionState == .active)

        let reviewJSON = #"{"kind":"needsReview","message":"All done"}"#
        let reviewEvent = try JSONDecoder().decode(AgentEvent.self, from: Data(reviewJSON.utf8))
        let reviewApplied = try TaskItem.applyAgentEvent(reviewEvent, to: task, modelContext: context)
        #expect(reviewApplied)
        #expect(task.status == .needsReview)
        #expect(task.lastAgentMessage == "All done")

        task.status = .inProgress
        try context.save()
        let failedJSON = #"{"kind":"failed","message":"Tool failure"}"#
        let failedEvent = try JSONDecoder().decode(AgentEvent.self, from: Data(failedJSON.utf8))
        let failedApplied = try TaskItem.applyAgentEvent(failedEvent, to: task, modelContext: context)
        #expect(failedApplied)
        #expect(task.status == .needsFeedback)
        #expect(task.sessionState == .errored)

        task.status = .inProgress
        try context.save()
        let attachmentsJSON = #"{"kind":"attachments","paths":["report.md","diff.patch"]}"#
        let attachmentsEvent = try JSONDecoder().decode(AgentEvent.self, from: Data(attachmentsJSON.utf8))
        let attachmentsApplied = try TaskItem.applyAgentEvent(attachmentsEvent, to: task, modelContext: context)
        #expect(attachmentsApplied)
        #expect(task.logs.contains { $0.role == .system && $0.text.contains("report.md") })

        let unknownJSON = #"{"kind":"unexpected","message":"huh"}"#
        let unknownEvent = try JSONDecoder().decode(AgentEvent.self, from: Data(unknownJSON.utf8))
        let unknownApplied = try TaskItem.applyAgentEvent(unknownEvent, to: task, modelContext: context)
        #expect(unknownApplied)
        #expect(task.logs.contains { $0.role == .system && $0.text.contains("Unknown agent event kind") })

        task.status = .inProgress
        task.lastAgentMessage = nil
        try context.save()
        let reasonJSON = #"{"kind":"needsFeedback","message":"Reason: Missing filename"}"#
        let reasonEvent = try JSONDecoder().decode(AgentEvent.self, from: Data(reasonJSON.utf8))
        let reasonApplied = try TaskItem.applyAgentEvent(reasonEvent, to: task, modelContext: context)
        #expect(reasonApplied)
        #expect(task.status == .needsFeedback)

        let followupJSON = #"{"kind":"needsFeedback","message":"Need file name and relative path."}"#
        let followupEvent = try JSONDecoder().decode(AgentEvent.self, from: Data(followupJSON.utf8))
        let followupApplied = try TaskItem.applyAgentEvent(followupEvent, to: task, modelContext: context)
        #expect(followupApplied)
        #expect(task.lastAgentMessage == "Reason: Missing filename\nNeed file name and relative path.")
    }

    @MainActor
    @Test func restartClearsSessionState() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Restart", folderBookmark: Data(), modelContext: context)
        let task = try TaskItem.create(title: "T4", details: "D4", board: board, modelContext: context)
        task.status = .needsFeedback
        task.sessionId = "sid"
        task.sessionState = .errored
        task.lastAgentMessage = "Fail"
        task.lastAgentEventAt = Date()
        task.processIdentifier = 1234
        try context.save()

        try TaskItem.restart(task, modelContext: context)
        #expect(task.status == .todo)
        #expect(task.sessionId == nil)
        #expect(task.sessionState == .none)
        #expect(task.lastAgentMessage == nil)
        #expect(task.lastAgentEventAt == nil)
        #expect(task.processIdentifier == nil)
    }

    @Test func codexJSONMapperMapsSessionAndAgentEvents() throws {
        var mapper = CodexJSONEventMapper()

        let threadStart = #"{"type":"thread.started","thread_id":"session-123"}"#
        let first = mapper.consumeCodexEnvelopeLine(threadStart)
        #expect(first.sessionID == "session-123")
        #expect(first.events.isEmpty)
        #expect(first.invalidEventLines.isEmpty)

        let assistantLine = #"{"type":"response.output_text.delta","delta":"{\"kind\":\"needsReview\",\"message\":\"Done\"}\n"}"#
        let second = mapper.consumeCodexEnvelopeLine(assistantLine)
        #expect(second.sessionID == nil)
        #expect(second.events.count == 1)
        #expect(second.events.first?.kind == .needsReview)
        #expect(second.events.first?.message == "Done")
        #expect(second.invalidEventLines.isEmpty)
    }

    @Test func codexJSONMapperReportsInvalidEventLines() {
        var mapper = CodexJSONEventMapper()
        let invalid = #"{"type":"response.output_text.delta","delta":"not-json\n"}"#
        let result = mapper.consumeCodexEnvelopeLine(invalid)

        #expect(result.events.isEmpty)
        #expect(result.invalidEventLines == ["not-json"])
    }

    @Test func codexJSONMapperParsesConcatenatedNeedsFeedbackEvents() {
        var mapper = CodexJSONEventMapper()
        let line = #"{"type":"response.output_text.delta","delta":"{\"type\":\"needsFeedback\",\"reason\":\"Missing filename or path to create new file. Please specify.\"}{\"kind\":\"needsFeedback\",\"message\":\"Need file name and relative path to create the new file.\"}\n"}"#
        let result = mapper.consumeCodexEnvelopeLine(line)

        #expect(result.invalidEventLines.isEmpty)
        #expect(result.events.count == 2)
        #expect(result.events[0].kind == .needsFeedback)
        #expect(result.events[0].message == "Reason: Missing filename or path to create new file. Please specify.")
        #expect(result.events[1].kind == .needsFeedback)
        #expect(result.events[1].message == "Need file name and relative path to create the new file.")
    }

    @Test func codexJSONMapperParsesPrefixedTextBeforeJSONEvent() {
        var mapper = CodexJSONEventMapper()
        let line = #"{"type":"response.output_text.delta","delta":"**Preparing filename prompt**{\"kind\":\"log\",\"message\":\"Ready to write the file.\"}\n"}"#
        let result = mapper.consumeCodexEnvelopeLine(line)

        #expect(result.invalidEventLines.isEmpty)
        #expect(result.events.count == 1)
        #expect(result.events[0].kind == .log)
        #expect(result.events[0].message == "Ready to write the file.")
    }

    @MainActor
    @Test func taskExecutionStartLaunchesAndSetsProcessIdentifier() async throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Exec", folderBookmark: Data([0x0A]), modelContext: context)
        let task = try TaskItem.create(title: "Run task", details: "Do work", board: board, modelContext: context)
        let controller = StubController(events: [.processStarted(pid: 4242)], shouldLaunch: true)

        let started = try TaskExecutionAction.start(
            taskID: task.id,
            in: board,
            modelContext: context,
            controller: controller
        )
        #expect(started)

        await controller.waitForLaunches(1)
        try await waitFor { task.processIdentifier == 4242 }
        #expect(task.status == .inProgress)
    }

    @MainActor
    @Test func taskExecutionMarksFailedForNonZeroExit() async throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Exec2", folderBookmark: Data([0x0B]), modelContext: context)
        let task = try TaskItem.create(title: "Run task", details: "Do work", board: board, modelContext: context)
        let controller = StubController(
            events: [
                .processStarted(pid: 100),
                .processExited(exitCode: 1, hadTerminalEvent: false),
            ],
            shouldLaunch: true
        )

        let started = try TaskExecutionAction.start(
            taskID: task.id,
            in: board,
            modelContext: context,
            controller: controller
        )
        #expect(started)

        await controller.waitForLaunches(1)
        try await waitFor { task.status == .needsFeedback && task.sessionState == .errored && task.processIdentifier == nil }
    }

    @MainActor
    @Test func taskExecutionRejectsDuplicateStartForSameTask() async throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Exec3", folderBookmark: Data([0x0C]), modelContext: context)
        let task = try TaskItem.create(title: "Run task", details: "Do work", board: board, modelContext: context)
        let controller = StubController(events: [], shouldLaunch: true)

        let first = try TaskExecutionAction.start(
            taskID: task.id,
            in: board,
            modelContext: context,
            controller: controller
        )
        #expect(first)

        let second = try TaskExecutionAction.start(
            taskID: task.id,
            in: board,
            modelContext: context,
            controller: controller
        )
        #expect(!second)
        await controller.waitForLaunches(1)
    }

    @MainActor
    @Test func sendFeedbackWithoutSessionDoesNotLaunchProcess() async throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Exec4", folderBookmark: Data([0x0D]), modelContext: context)
        let task = try TaskItem.create(title: "Run task", details: "Do work", board: board, modelContext: context)
        task.status = .needsFeedback
        task.sessionId = nil
        try context.save()
        let controller = StubController(events: [], shouldLaunch: true)

        let sent = try TaskExecutionAction.sendFeedback(
            "more details",
            taskID: task.id,
            in: board,
            modelContext: context,
            controller: controller
        )
        #expect(!sent)
        #expect(task.status == .needsFeedback)
        #expect(task.lastAgentMessage == "Session missing/invalid. Restart task.")
        let launches = await controller.launchCount
        #expect(launches == 0)
    }

    @MainActor
    @Test func respondToAgentLaunchesWithExistingSessionID() async throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let board = try Board.create(name: "Exec5", folderBookmark: Data([0x0E]), modelContext: context)
        let task = try TaskItem.create(title: "Run task", details: "Do work", board: board, modelContext: context)
        task.status = .inProgress
        task.sessionId = "session-xyz"
        task.processIdentifier = nil
        try context.save()
        let controller = StubController(events: [.processStarted(pid: 55)], shouldLaunch: true)

        let sent = try TaskExecutionAction.respondToAgent(
            "Please continue with this change.",
            taskID: task.id,
            in: board,
            modelContext: context,
            controller: controller
        )
        #expect(sent)

        await controller.waitForLaunches(1)
        let launchSessionID = await controller.lastRequestSessionID()
        #expect(launchSessionID == "session-xyz")
        #expect(task.status == .inProgress)
    }

    @MainActor
    private func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema([Board.self, TaskItem.self, LogEntry.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}

private actor StubController: AgentProcessControlling {
    private(set) var launchCount = 0
    private var requests: [AgentRunRequest] = []
    private let events: [AgentControllerEvent]
    private let shouldLaunch: Bool

    init(events: [AgentControllerEvent], shouldLaunch: Bool) {
        self.events = events
        self.shouldLaunch = shouldLaunch
    }

    func startRun(
        request: AgentRunRequest,
        eventHandler: @escaping (AgentControllerEvent) -> Void
    ) async throws -> Bool {
        launchCount += 1
        requests.append(request)
        for event in events {
            eventHandler(event)
        }
        return shouldLaunch
    }

    func waitForLaunches(_ expected: Int) async {
        while launchCount < expected {
            await Task.yield()
        }
    }

    func lastRequestSessionID() -> String? {
        requests.last?.sessionID
    }
}

@MainActor
private func waitFor(
    timeoutNanoseconds: UInt64 = 1_000_000_000,
    condition: @escaping @MainActor () -> Bool
) async throws {
    let start = DispatchTime.now().uptimeNanoseconds
    while !condition() {
        if DispatchTime.now().uptimeNanoseconds - start > timeoutNanoseconds {
            Issue.record("Timed out while waiting for asynchronous condition.")
            throw TimeoutError()
        }
        try await Task.sleep(nanoseconds: 5_000_000)
    }
}

private struct TimeoutError: Error {}
