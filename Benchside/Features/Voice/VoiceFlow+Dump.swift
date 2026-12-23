/// Brain dumps go on longer than one recognition, and people stop to think in them.
extension VoiceFlow {
    /// What ended the listening. Nil if the recognizer ended by itself.
    enum Ending { case person, limit }

    /// What may be missing from a long dump. The reply says so.
    enum Gap: String { case seams, ending }

    /// Eight minutes or so. A microphone that was forgotten has to close at some point.
    static let mostDumpPieces = 9

    /// True once there are words of a dump, whether it was asked for before or in the same breath.
    func isDump(_ text: String) -> Bool {
        if conversation.jot == .dump { return true }
        guard !conversation.isTakingNote, case .jot(.dump, let words) = conversation.parser.parse(text).intent else { return false }
        return !words.isEmpty
    }

    /// Listens on until the person stops, and adds what comes to `text`. Only for a dump that
    /// was not over yet: the recognizer has a time limit and may also end by itself.
    func restOfDump(after text: String) async -> String {
        guard isDump(text), !isCalledOff(text) else { return text }
        var all = text
        for _ in 1..<Self.mostDumpPieces {
            guard ending != .person, !Task.isCancelled else { return all }
            guard let more = await nextPiece(after: all) else {
                gap = (all, .ending)
                return all
            }
            guard !more.isEmpty else { return all }
            all += " " + more
            // A word can fall between two recognitions.
            gap = (all, .seams)
        }
        if ending != .person { gap = (all, .ending) }
        return all
    }

    /// "Never mind" is no dump.
    private func isCalledOff(_ text: String) -> Bool {
        if case .command(let command) = conversation.parser.parse(text).intent { [.reject, .cancel, .undo].contains(command) } else { false }
    }

    /// Empty if nothing more was said. Nil if the microphone failed.
    private func nextPiece(after text: String) async -> String? {
        var piece = ""
        ending = nil
        activity = .listening(text)
        let stream = listener.listen(for: phrases + (things?.names ?? []), isHandsFree: isHandsFree)
        startTimer(.thinking) { flow in
            flow.ending = .person
            flow.listener.cancel()
        }
        let limit = startLimit { $0.finishListening(.limit) }
        defer {
            limit.cancel()
            stopTimer()
        }
        do {
            for try await transcript in stream {
                guard !Task.isCancelled else { return piece }
                if !transcript.text.isEmpty, transcript.text != piece {
                    piece = transcript.text
                    activity = .listening("\(text) \(piece)")
                    if ending == nil { startTimer(.thinking) { $0.finishListening() } }
                }
                if transcript.isFinal { break }
            }
        } catch ListenProblem.noSpeech {
            return piece
        } catch {
            if piece.isEmpty { return nil }
            // What was heard is kept, and there is nothing to go on with.
            ending = .person
            gap = ("\(text) \(piece)", .ending)
        }
        return piece
    }

    /// Never claims more than was heard.
    func withGap(_ reply: Conversation.Reply, for intent: Intent) -> Conversation.Reply {
        guard case .jot(.dump, let words) = intent, let gap, gap.words.hasSuffix(words) else { return reply }
        self.gap = nil
        return .init(reply.text, spoken: reply.spoken, warning: Copy.text("said.dump.\(gap.kind.rawValue)"))
    }
}
