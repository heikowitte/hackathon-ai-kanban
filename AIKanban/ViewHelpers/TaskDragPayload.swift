import CoreTransferable
import Foundation
import UniformTypeIdentifiers

struct TaskDragPayload: Codable, Transferable {
    let taskID: UUID
    let sourceStatus: TaskStatus

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .taskDragPayload)
    }
}

extension UTType {
    static let taskDragPayload = UTType(exportedAs: "group.saas.AIKanban.task-drag-payload")
}
