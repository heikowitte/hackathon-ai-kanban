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

    @MainActor
    static func rename(
        _ board: Board,
        to name: String,
        modelContext: ModelContext
    ) throws -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return false }
        guard board.name != trimmedName else { return false }
        board.name = trimmedName
        try modelContext.save()
        return true
    }

    @MainActor
    static func updateFolder(
        _ board: Board,
        to folderBookmark: Data,
        modelContext: ModelContext
    ) throws {
        board.folderBookmark = folderBookmark
        try modelContext.save()
    }

    @MainActor
    static func duplicateTodoTasks(
        from sourceBoard: Board,
        modelContext: ModelContext
    ) throws -> Board {
        let allBoards = try modelContext.fetch(FetchDescriptor<Board>())
        let existingNames = allBoards.map(\.name)
        let duplicatedName = nextDuplicateName(for: sourceBoard.name, existingNames: existingNames)

        let duplicatedBoard = Board(
            name: duplicatedName,
            folderBookmark: sourceBoard.folderBookmark
        )
        modelContext.insert(duplicatedBoard)

        let todoTasks = sourceBoard.tasks.filter { $0.status == .todo }
        for sourceTask in todoTasks {
            let now = Date()
            let duplicatedTask = TaskItem(
                title: sourceTask.title,
                details: sourceTask.details,
                status: .todo,
                createdAt: now,
                updatedAt: now,
                board: duplicatedBoard
            )
            modelContext.insert(duplicatedTask)
        }

        try modelContext.save()
        return duplicatedBoard
    }

    private static func nextDuplicateName(for originalName: String, existingNames: [String]) -> String {
        let trimmedOriginal = originalName.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseName = trimmedOriginal.isEmpty ? "Board" : trimmedOriginal
        let escapedBase = NSRegularExpression.escapedPattern(for: baseName)
        let pattern = #"^"# + escapedBase + #" Copy(?: (\d+))?$"#
        let regex = try? NSRegularExpression(pattern: pattern)

        var highestSuffix = existingNames.contains("\(baseName) Copy") ? 1 : 0

        for name in existingNames {
            guard let regex else { continue }
            let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let range = NSRange(trimmedName.startIndex..<trimmedName.endIndex, in: trimmedName)
            guard let match = regex.firstMatch(in: trimmedName, options: [], range: range) else { continue }
            guard match.numberOfRanges > 1 else { continue }

            let suffixRange = match.range(at: 1)
            if suffixRange.location == NSNotFound {
                highestSuffix = max(highestSuffix, 1)
                continue
            }

            guard let swiftRange = Range(suffixRange, in: trimmedName),
                  let suffix = Int(trimmedName[swiftRange]) else {
                continue
            }
            highestSuffix = max(highestSuffix, suffix)
        }

        if highestSuffix == 0 {
            return "\(baseName) Copy"
        }

        return "\(baseName) Copy \(highestSuffix + 1)"
    }
}
