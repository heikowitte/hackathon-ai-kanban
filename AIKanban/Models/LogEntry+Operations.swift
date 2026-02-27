import Foundation
import SwiftData

extension LogEntry {
    @MainActor
    static func append(
        to task: TaskItem,
        role: LogRole,
        text: String,
        at timestamp: Date = Date(),
        modelContext: ModelContext
    ) throws -> LogEntry {
        let entry = LogEntry(timestamp: timestamp, role: role, text: text, task: task)
        modelContext.insert(entry)
        task.updatedAt = timestamp
        try modelContext.save()
        return entry
    }
}
