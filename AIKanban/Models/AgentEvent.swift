import Foundation

enum AgentEventKind: String, Codable, Sendable {
    case log
    case needsFeedback
    case needsReview
    case failed
    case session
    case attachments
    case unknown

    init(rawValueOrUnknown value: String) {
        self = AgentEventKind(rawValue: value) ?? .unknown
    }
}

struct AgentEvent: Decodable, Sendable {
    let kind: AgentEventKind
    let rawKind: String
    let message: String?
    let sessionId: String?
    let paths: [String]?

    private enum CodingKeys: String, CodingKey {
        case kind
        case message
        case sessionId
        case paths
    }

    init(
        kind: AgentEventKind,
        rawKind: String? = nil,
        message: String? = nil,
        sessionId: String? = nil,
        paths: [String]? = nil
    ) {
        self.kind = kind
        self.rawKind = rawKind ?? kind.rawValue
        self.message = message
        self.sessionId = sessionId
        self.paths = paths
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawKind = try container.decode(String.self, forKey: .kind)

        self.kind = AgentEventKind(rawValueOrUnknown: rawKind)
        self.rawKind = rawKind
        self.message = try container.decodeIfPresent(String.self, forKey: .message)
        self.sessionId = try container.decodeIfPresent(String.self, forKey: .sessionId)
        self.paths = try container.decodeIfPresent([String].self, forKey: .paths)
    }
}
