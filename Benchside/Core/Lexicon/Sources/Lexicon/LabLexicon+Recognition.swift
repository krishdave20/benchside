extension LabLexicon {
    /// Apple asks for no more than 100 phrases, each one or two words where possible.
    /// Source: the documentation for `SFSpeechRecognitionRequest.contextualStrings`.
    public static let recognizerPhraseLimit = 100

    /// Phrases for `SFSpeechRecognitionRequest.contextualStrings`, most useful first.
    ///
    /// Terms in the active toolkits come first, then the rest fill any space left, so an
    /// inactive toolkit is never locked out. Within each group the order is priority, then
    /// how high the phrase sits in its term's own list, then file order.
    ///
    /// Pass a smaller `limit` to leave room for other phrases, such as protocol names.
    public func contextualStrings(
        for activeToolkits: Set<Toolkit>,
        limit: Int = recognizerPhraseLimit
    ) -> [String] {
        let ranked = terms.enumerated().flatMap { position, term in
            let group = term.toolkits.isDisjoint(with: activeToolkits) ? 1 : 0
            return term.biasPhrases.enumerated().map { place, phrase in
                (phrase: phrase, rank: [group, term.priority.rank, place, position])
            }
        }
        .sorted { $0.rank.lexicographicallyPrecedes($1.rank) }

        var seen: Set<String> = []
        let unique = ranked.map(\.phrase).filter { seen.insert($0.lowercased()).inserted }
        return Array(unique.prefix(max(0, min(limit, Self.recognizerPhraseLimit))))
    }
}
