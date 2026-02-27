import Foundation
import SwiftData

@Model
final class Board {
    @Attribute(.unique) var id: UUID
    var name: String
    var folderBookmark: Data
    @Relationship(deleteRule: .cascade, inverse: \TaskItem.board) var tasks: [TaskItem]

    init(
        id: UUID = UUID(),
        name: String,
        folderBookmark: Data,
        tasks: [TaskItem] = []
    ) {
        self.id = id
        self.name = name
        self.folderBookmark = folderBookmark
        self.tasks = tasks
    }
}
