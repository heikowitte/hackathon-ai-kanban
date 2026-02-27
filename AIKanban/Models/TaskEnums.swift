import Foundation

enum TaskStatus: String, Codable, CaseIterable {
    case todo
    case needsFeedback
    case inProgress
    case needsReview
    case done
}

enum SessionState: String, Codable, CaseIterable {
    case none
    case active
    case finished
    case errored
}

enum LogRole: String, Codable, CaseIterable {
    case user
    case agent
    case system
}
