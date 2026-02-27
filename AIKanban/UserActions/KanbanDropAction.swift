import Foundation
import SwiftData

enum KanbanDropAction {
    @MainActor
    static func canDrop(from: TaskStatus, to: TaskStatus) -> Bool {
        switch (from, to) {
        case (.todo, .inProgress), (.needsReview, .done):
            true
        default:
            false
        }
    }

    @MainActor
    static func applyDrop(
        taskID: UUID,
        to targetStatus: TaskStatus,
        in board: Board,
        modelContext: ModelContext
    ) throws -> Bool {
        guard let task = board.tasks.first(where: { $0.id == taskID }) else {
            return false
        }

        guard canDrop(from: task.status, to: targetStatus) else {
            return false
        }

        switch (task.status, targetStatus) {
        case (.todo, .inProgress):
            return try TaskExecutionAction.start(
                taskID: task.id,
                in: board,
                modelContext: modelContext
            )
        case (.needsReview, .done):
            return try TaskItem.approve(task, modelContext: modelContext)
        default:
            return false
        }
    }
}
