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
}
