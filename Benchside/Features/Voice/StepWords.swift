import Foundation

/// What is said about a step. The saved words go in unchanged.
struct StepWords {
    let protocols = ProtocolText()
    private let run = RunText()

    var end: Conversation.Reply { .init(Copy.text("steps.end")) }

    /// "Step 3 of 8. Spin. 1 min.", with a line before or after it.
    func place(_ item: ProtocolRun, after opening: String? = nil, ending: String? = nil) -> Conversation.Reply {
        guard let step = item.current else { return end }
        let time = step.step.timer.map(protocols.timer)
        func line(_ time: String?) -> String { join([opening, run.place(item), step.step.name, time, ending]) }
        return .init(line(time?.screen), spoken: line(time?.spoken))
    }

    /// The whole step, for "read me the step".
    func whole(_ step: ProtocolStep, in item: ProtocolRun) -> Conversation.Reply {
        let facts = protocols.facts(step)
        func line(_ facts: [String]) -> String { join([run.place(item), step.name] + facts + [step.notes]) }
        return .init(line(facts.map(\.screen)), spoken: line(facts.map(\.spoken)))
    }

    func next(_ step: ProtocolStep?) -> Conversation.Reply {
        guard let step else { return .init(Copy.text("protocol.run.end") + ".") }
        let time = step.timer.map(protocols.timer)
        func line(_ time: String?) -> String { join([Copy.text("protocol.run.upNext", step.name), time]) }
        return .init(line(time?.screen), spoken: line(time?.spoken))
    }

    func time(_ step: ProtocolStep) -> Conversation.Reply {
        guard let time = step.timer.map(protocols.timer) else { return .init(Copy.text("steps.noTime")) }
        return .init(Copy.text("steps.time", time.screen), spoken: Copy.text("steps.time", time.spoken))
    }

    /// Each part as a sentence of its own, so that the voice stops between them.
    private func join(_ parts: [String?]) -> String {
        parts.compactMap { $0?.nilIfBlank }.map { part in
            part.last.map { ".!?:".contains($0) } == true ? part : part + "."
        }.joined(separator: " ")
    }
}
