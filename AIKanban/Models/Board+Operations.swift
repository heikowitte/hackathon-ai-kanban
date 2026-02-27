import Foundation
import SwiftData

extension Board {
    @MainActor
    static func create(
        name: String,
        folderBookmark: Data,
        modelContext: ModelContext
    ) throws -> Board {
        let board = Board(name: name, folderBookmark: folderBookmark)
        modelContext.insert(board)
        try modelContext.save()
        return board
    }

    @MainActor
    static func delete(
        _ board: Board,
        modelContext: ModelContext
    ) throws {
        modelContext.delete(board)
        try modelContext.save()
    }
}
