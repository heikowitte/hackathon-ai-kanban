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

        guard let data = pending.data(using: .utf8),
              let event = try? decoder.decode(AgentEvent.self, from: data) else {
            return CodexJSONMappingResult(events: [], invalidEventLines: [pending], sessionID: nil)
        }

        return CodexJSONMappingResult(events: [event], invalidEventLines: [], sessionID: nil)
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

            guard let data = trimmed.data(using: .utf8),
                  let event = try? decoder.decode(AgentEvent.self, from: data) else {
                invalidLines.append(trimmed)
                continue
            }

            events.append(event)
        }

        return (events, invalidLines)
    }
}

struct CodexJSONMappingResult {
    let events: [AgentEvent]
    let invalidEventLines: [String]
    let sessionID: String?
}
