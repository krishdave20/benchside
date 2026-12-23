import Foundation

/// One of several timers asked for in one sentence.
struct NamedTime: Hashable, Sendable {
    let name: String
    let duration: TimeSpan
}

/// "Five minutes for the wash and ten for the gel." A second number without a unit has the first one's.
enum TimerPairRules {
    private static let openings = [
        "can you do", "can you set", "can you start", "could you do", "could you set", "set timers for", "set two timers", "start two timers", "set",
        "start", "do", "timers for", "two timers", "i need", "give me", "",
    ]

    static func parse(_ utterance: Utterance, _ elements: [Element]) -> Utterance.Result? {
        let tokens = utterance.trimmed
        guard elements.contains(where: { $0.duration != nil }) else { return nil }
        var times: [NamedTime] = []
        var index = 0
        // Nothing but a known opening may come before the first time.
        while index < elements.count, elements[index].isWord { index += 1 }
        guard index < elements.count else { return nil }
        let lead = tokens[..<elements[index].tokens.lowerBound].map(\.word).filter { $0 != "a" }.joined(separator: " ")
        guard openings.contains(lead) else { return nil }
        var unit: TimeSpan.Unit?
        while index < elements.count {
            let duration: TimeSpan
            if let said = elements[index].duration {
                unit = Utterance(elements[index].text).tokens.compactMap(UnitReader.time).last ?? unit
                duration = said
            } else if let number = elements[index].number, number > 0, let unit {
                duration = TimeSpan(number, unit)
            } else {
                return nil
            }
            index += 1
            var words: [String] = []
            while index < elements.count, elements[index].isWord {
                words.append(elements[index].text)
                index += 1
            }
            if words.first == "timer" { words.removeFirst() }
            guard words.first == "for" else { return nil }
            words.removeFirst()
            while let last = words.last, ["and", "then", "please", ","].contains(last) { words.removeLast() }
            while let first = words.first, ["the", "my", "a", "an"].contains(first) { words.removeFirst() }
            // "5 minutes for 10 samples" and long sentences are something else.
            guard (1...4).contains(words.count), !words.contains("for") else { return nil }
            times.append(NamedTime(name: words.joined(separator: " ").lowercased(), duration: duration))
        }
        return times.count > 1 ? (.startTimers(times), []) : nil
    }
}

/// "What's on my plate today", "plan my day" and "add PCR at 2 to my day".
enum DayRules {
    private static let asks: Set = [
        "plan my day", "plan the day", "plan my day for me", "help me plan my day", "whats on today", "whats on my plate", "whats on my plate today",
        "what do i have today", "what do i have on today", "what have i got today", "what have i got on today", "whats my day look like",
        "what does my day look like", "hows my day looking", "whats the plan", "whats the plan today", "whats the plan for today", "whats my plan",
        "whats my plan today", "whats my plan for today", "whats my schedule", "whats my schedule today", "what am i doing today",
        "whats left today", "what else do i have today", "whats next today",
    ]
    private static let lists = ["my day", "my plan", "the plan", "the day", "todays plan", "my schedule", "the schedule", "my day today", "my plan for today"]

    static func parse(_ utterance: Utterance) -> Utterance.Result? {
        let words = utterance.trimmed.map { plain($0.word) }
        if asks.contains(words.joined(separator: " ")) { return (.day(nil), []) }
        guard let first = words.first, ["add", "put"].contains(first) else { return nil }
        for list in lists {
            let list = list.split(separator: " ").map(String.init)
            for link in ["to", "on", "in"] {
                let phrase = [link] + list
                // "Add PCR at 2 to my day" and "add PCR to my day at 2" are the same.
                guard words.count > phrase.count + 1,
                    let start = (1...(words.count - phrase.count)).last(where: { Array(words[$0..<($0 + phrase.count)]) == phrase }), start > 1
                else { continue }
                let kept = utterance.trimmed[1..<start] + utterance.trimmed[(start + phrase.count)...]
                return (.day(kept.map(\.text).joined(separator: " ")), [])
            }
        }
        return nil
    }

    private static func plain(_ word: String) -> String { word.filter { $0 != "'" && $0 != "\u{2019}" } }
}

/// The five tabs, for "open the notebook".
enum Page: String, Hashable, Sendable, CaseIterable {
    case bench, timers, protocols, notebook, settings

    private static let openings = ["open", "open up", "show me", "show", "go to", "take me to", "bring up"]

    static func parse(_ utterance: Utterance) -> Utterance.Result? {
        let words = utterance.trimmed.map(\.word)
        for opening in openings.map({ $0.split(separator: " ").map(String.init) }) where words.starts(with: opening) {
            var rest = words.dropFirst(opening.count)
            if let first = rest.first, ["the", "my"].contains(first) { rest = rest.dropFirst() }
            if let last = rest.last, ["tab", "page", "screen"].contains(last) { rest = rest.dropLast() }
            guard rest.count == 1, let word = rest.first else { continue }
            if let page = Page(rawValue: word) ?? Page(rawValue: word + "s") { return (.open(page), []) }
        }
        return nil
    }
}
