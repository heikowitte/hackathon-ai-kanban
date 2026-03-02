import Foundation
import SwiftUI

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

    var themeColor: Color {
        switch self {
        case .todo:
            Color(red: 0.0, green: 166.0 / 255.0, blue: 251.0 / 255.0)
        case .needsFeedback:
            Color(red: 241.0 / 255.0, green: 91.0 / 255.0, blue: 181.0 / 255.0)
        case .inProgress:
            Color(red: 0.0, green: 196.0 / 255.0, blue: 154.0 / 255.0)
        case .needsReview:
            Color(red: 1.0, green: 159.0 / 255.0, blue: 28.0 / 255.0)
        case .done:
            Color(red: 108.0 / 255.0, green: 99.0 / 255.0, blue: 1.0)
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

    var columnFillGradient: LinearGradient {
        LinearGradient(
            colors: [
                .white.opacity(0.95),
                themeColor.opacity(0.16)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
