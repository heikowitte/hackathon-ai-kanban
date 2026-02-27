import Foundation
import SwiftData

@Model
final class LogEntry {
    @Attribute(.unique) var id: UUID
    var timestamp: Date
    var role: LogRole
    var text: String
    var task: TaskItem?

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        role: LogRole,
        text: String,
        task: TaskItem? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.role = role
        self.text = text
        self.task = task
    }
}
