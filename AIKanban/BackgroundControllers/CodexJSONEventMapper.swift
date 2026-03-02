import Foundation

struct CodexJSONEventMapper {
    private var assistantBuffer = ""
    private let decoder = JSONDecoder()

    nonisolated init() {}

    mutating func consumeCodexEnvelopeLine(_ line: String) -> CodexJSONMappingResult {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return CodexJSONMappingResult(events: [], invalidEventLines: [], sessionID: nil)
        }

        guard let data = trimmed.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) else {
            return CodexJSONMappingResult(events: [], invalidEventLines: [], sessionID: nil)
        }

        let sessionID = extractSessionID(from: json)
        let fragments = extractTextFragments(from: json)

        var events: [AgentEvent] = []
        var invalidEventLines: [String] = []

        for fragment in fragments {
            assistantBuffer.append(fragment)
            let parsed = parseCompleteEventLines()
            events.append(contentsOf: parsed.events)
            invalidEventLines.append(contentsOf: parsed.invalidLines)
        }

        return CodexJSONMappingResult(events: events, invalidEventLines: invalidEventLines, sessionID: sessionID)
    }

    mutating func flushPendingEvents() -> CodexJSONMappingResult {
        let pending = assistantBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
        assistantBuffer = ""

        guard !pending.isEmpty else {
            return CodexJSONMappingResult(events: [], invalidEventLines: [], sessionID: nil)
        }

        guard let events = parseCandidateEvents(from: pending) else {
            return CodexJSONMappingResult(events: [], invalidEventLines: [pending], sessionID: nil)
        }

        return CodexJSONMappingResult(events: events, invalidEventLines: [], sessionID: nil)
    }

    private func extractSessionID(from json: Any) -> String? {
        guard let dictionary = json as? [String: Any],
              let type = dictionary["type"] as? String,
              type == "thread.started",
              let threadID = dictionary["thread_id"] as? String,
              !threadID.isEmpty else {
            return nil
        }

        return threadID
    }

    private func extractTextFragments(from json: Any) -> [String] {
        var fragments: [String] = []
        collectTextFragments(from: json, into: &fragments)
        return fragments
    }

    private func collectTextFragments(from value: Any, into fragments: inout [String]) {
        if let dictionary = value as? [String: Any] {
            for (key, childValue) in dictionary {
                if key == "text" || key == "delta" || key == "output_text" || key == "message" {
                    if let text = childValue as? String {
                        fragments.append(text)
                    } else {
                        collectTextFragments(from: childValue, into: &fragments)
                    }
                } else {
                    collectTextFragments(from: childValue, into: &fragments)
                }
            }
            return
        }

        if let array = value as? [Any] {
            for childValue in array {
                collectTextFragments(from: childValue, into: &fragments)
            }
        }
    }

    private mutating func parseCompleteEventLines() -> (events: [AgentEvent], invalidLines: [String]) {
        var events: [AgentEvent] = []
        var invalidLines: [String] = []

        while let newlineIndex = assistantBuffer.firstIndex(of: "\n") {
            let line = String(assistantBuffer[..<newlineIndex])
            assistantBuffer.removeSubrange(...newlineIndex)

            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }

            guard let parsedEvents = parseCandidateEvents(from: trimmed) else {
                invalidLines.append(trimmed)
                continue
            }

            events.append(contentsOf: parsedEvents)
        }

        return (events, invalidLines)
    }

    private func parseCandidateEvents(from line: String) -> [AgentEvent]? {
        if let event = decodeEvent(from: line) {
            return [event]
        }

        guard let jsonObjects = splitJSONObjectStream(from: line) else {
            return nil
        }

        var events: [AgentEvent] = []
        events.reserveCapacity(jsonObjects.count)

        for jsonObject in jsonObjects {
            guard let event = decodeEvent(from: jsonObject) else {
                return nil
            }
            events.append(event)
        }

        return events.isEmpty ? nil : events
    }

    private func decodeEvent(from jsonLine: String) -> AgentEvent? {
        guard let data = jsonLine.data(using: .utf8) else { return nil }

        if let event = try? decoder.decode(AgentEvent.self, from: data) {
            return event
        }

        guard let fallback = try? decoder.decode(LegacyAgentEvent.self, from: data) else {
            return nil
        }

        let normalizedMessage = normalizeMessage(message: fallback.message, reason: fallback.reason)
        return AgentEvent(
            kind: AgentEventKind(rawValueOrUnknown: fallback.type),
            rawKind: fallback.type,
            message: normalizedMessage,
            sessionId: fallback.sessionId,
            paths: fallback.paths
        )
    }

    private func normalizeMessage(message: String?, reason: String?) -> String? {
        let normalizedMessage = message?.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedReason = reason?.trimmingCharacters(in: .whitespacesAndNewlines)

        if let normalizedMessage, !normalizedMessage.isEmpty,
           let normalizedReason, !normalizedReason.isEmpty {
            if normalizedMessage == normalizedReason {
                return normalizedMessage
            }
            return "\(normalizedMessage)\nReason: \(normalizedReason)"
        }

        if let normalizedMessage, !normalizedMessage.isEmpty {
            return normalizedMessage
        }

        if let normalizedReason, !normalizedReason.isEmpty {
            return "Reason: \(normalizedReason)"
        }

        return nil
    }

    private func splitJSONObjectStream(from line: String) -> [String]? {
        var objects: [String] = []
        var objectStart: String.Index?
        var depth = 0
        var isInString = false
        var isEscaping = false

        var index = line.startIndex
        while index < line.endIndex {
            let character = line[index]

            if isInString {
                if isEscaping {
                    isEscaping = false
                } else if character == "\\" {
                    isEscaping = true
                } else if character == "\"" {
                    isInString = false
                }
            } else {
                if character == "\"" && depth > 0 {
                    isInString = true
                } else if character == "{" {
                    if depth == 0 {
                        objectStart = index
                    }
                    depth += 1
                } else if character == "}" {
                    guard depth > 0 else { return nil }
                    depth -= 1
                    if depth == 0, let objectStart {
                        let nextIndex = line.index(after: index)
                        objects.append(String(line[objectStart..<nextIndex]))
                    }
                }
            }

            index = line.index(after: index)
        }

        guard !isInString, depth == 0 else { return nil }
        return objects.isEmpty ? nil : objects
    }
}

struct CodexJSONMappingResult {
    let events: [AgentEvent]
    let invalidEventLines: [String]
    let sessionID: String?
}

private struct LegacyAgentEvent: Decodable {
    let type: String
    let message: String?
    let reason: String?
    let sessionId: String?
    let paths: [String]?
}
