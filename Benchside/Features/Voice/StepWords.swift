import Foundation

/// What is said about a step. The saved words go in unchanged.
struct StepWords {
    let protocols = ProtocolText()
    private let run = RunText()

    var end: Conversation.Reply { .init(Copy.text("steps.end")) }

    /// "Step 3 of 8. Spin. 1 min.", with a line before or after it.
    func place(
        _ item: ProtocolRun, after opening: String? = nil, ending: String? = nil, spokenEnding: String? = nil
    ) -> Conversation.Reply {
        guard let step = item.current else { return end }
        let time = step.step.timer.map(protocols.timer)
        func line(_ time: String?, _ ending: String?) -> String { join([opening, run.place(item), step.step.name, time, ending]) }
        return .init(line(time?.screen, ending), spoken: line(time?.spoken, spokenEnding ?? ending))
    }

    /// The whole step, for "read me the step".
    func whole(_ step: ProtocolStep, in item: ProtocolRun) -> Conversation.Reply {
        let facts = protocols.facts(step)
        func line(_ facts: [String]) -> String { join([run.place(item), step.name] + facts + [step.notes]) }
        let parts = Self.parts(line(facts.map(\.spoken)))
        var reply = Conversation.Reply(line(facts.map(\.screen)), spoken: parts.first)
        reply.rest = Array(parts.dropFirst())
        return reply
    }

    /// A long step in parts, so nobody has to remember all of it at once. Only the pauses are ours:
    /// put together again, the parts are the step word for word.
    static func parts(_ text: String, longest: Int = 160) -> [String] {
        var parts: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { _, _, range, _ in
            let sentence = String(text[range])
            if let last = parts.last, last.count + sentence.count <= longest {
                parts[parts.count - 1] += sentence
            } else {
                parts.append(sentence)
            }
        }
        return parts.isEmpty ? [text] : parts
    }

    /// Saved sentences as they are, the long ones in parts.
    func sentences(_ screen: [String?], spoken: [String?]? = nil) -> Conversation.Reply {
        let parts = Self.parts(join(spoken ?? screen))
        var reply = Conversation.Reply(join(screen), spoken: parts.first)
        reply.rest = Array(parts.dropFirst())
        return reply
    }

    func next(_ step: ProtocolStep?) -> Conversation.Reply {
        guard let step else { return .init(Copy.text("protocol.run.end") + ".") }
        let time = step.timer.map(protocols.timer)
        func line(_ time: String?) -> String { join([Copy.text("protocol.run.upNext", step.name), time]) }
        return .init(line(time?.screen), spoken: line(time?.spoken))
    }

    /// Each part as a sentence of its own, so that the voice stops between them.
    private func join(_ parts: [String?]) -> String {
        parts.compactMap { $0?.nilIfBlank }.map { part in
            part.last.map { ".!?:".contains($0) } == true ? part : part + "."
        }.joined(separator: " ")
    }
}
