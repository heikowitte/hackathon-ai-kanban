import Foundation

extension TaskStatus {
    static let orderedKanbanStates: [TaskStatus] = [
        .todo,
        .needsFeedback,
        .inProgress,
        .needsReview,
        .done
    ]

    var displayTitle: String {
        switch self {
        case .todo:
            "To Do"
        case .needsFeedback:
            "Needs Feedback"
        case .inProgress:
            "In Progress"
        case .needsReview:
            "Needs Review"
        case .done:
            "Done"
        }
    }

    var symbolName: String {
        switch self {
        case .todo:
            "square.grid.2x2.fill"
        case .needsFeedback:
            "ellipsis.bubble.fill"
        case .inProgress:
            "bolt.fill"
        case .needsReview:
            "checklist.checked"
        case .done:
            "sparkles"
        }
    }

    var themeColorSlot: ThemeColorSlot {
        switch self {
        case .todo:
            .todo
        case .needsFeedback:
            .needsFeedback
        case .inProgress:
            .inProgress
        case .needsReview:
            .needsReview
        case .done:
            .done
        }
    }
}
