import Foundation
import SwiftData

@Model
final class TaskItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var details: String
    var status: TaskStatus
    var createdAt: Date
    var updatedAt: Date
    var sessionId: String?
    var sessionState: SessionState
    var lastAgentMessage: String?
    var lastAgentEventAt: Date?
    var processIdentifier: Int32?
    var board: Board?
    @Relationship(deleteRule: .cascade, inverse: \LogEntry.task) var logs: [LogEntry]

    init(
        id: UUID = UUID(),
        title: String,
        details: String,
        status: TaskStatus = .todo,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        sessionId: String? = nil,
        sessionState: SessionState = .none,
        lastAgentMessage: String? = nil,
        lastAgentEventAt: Date? = nil,
        processIdentifier: Int32? = nil,
        board: Board? = nil,
        logs: [LogEntry] = []
    ) {
        self.id = id
        self.title = title
        self.details = details
        self.status = status
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.sessionId = sessionId
        self.sessionState = sessionState
        self.lastAgentMessage = lastAgentMessage
        self.lastAgentEventAt = lastAgentEventAt
        self.processIdentifier = processIdentifier
        self.board = board
        self.logs = logs
    }
}
