import Foundation

/// Puts back what a recognizer often turns bench talk into, such as "heat shop" for "heat shock".
///
/// Only for speech, and only a suggestion: whatever comes out of here has to be asked about.
enum GuessRepairs {
    /// A pattern counts only if the whole sentence matches `context`, so that "aid" stays "aid"
    /// anywhere but in a master mix.
    private struct Repair {
        let context: String
        let pattern: String
        let result: String

        init(_ context: String, _ pattern: String, _ result: String) {
            self.context = context
            self.pattern = pattern
            self.result = result
        }
    }

    private static let dilution = "dilute|dial|delete|molar"
    private static let resuspension = #"(nmol|nano ?m|animals).*\bprim(e|er|ers|ary)\b"#
    private static let buffer = #"^(make|me|making)\b.*\b(1|one) ?x"#
    private static let free = #"^(note|no|not|node|remind|start|set|stop|how long)\b"#

    private static let repairs = [
        // Numbers in pieces.
        Repair("", #"(?<![\d.])\. ?(?=\d)"#, "0."),
        Repair("", #"\b(\d{1,3}) (0{2,3})\b"#, "$1$2"),
        Repair("", #"\b([1-9]) ([1-9]0) (?=(m|µ|u|n|mill?i|micro|nano)?(mol|l\b|g\b|mils?\b|meals|lit))"#, "$1$2 "),
        Repair("master ?mix", #"\b(aid|ate|egg)\b(?= reaction)"#, "8"),
        Repair("^split", #"\b1 ?2 ?(\d{1,2})[.]?$"#, "1 to $1"),
        Repair("^split", #"\bone,? two,? (three|four|five|six|eight|ten)[.]?$"#, "1 to $1"),
        // Units.
        Repair("\(dilution)|grams|\(resuspension)", #"\bmicro ?(?!mol(e|es)\b)(m[aeio]l?[ael]|mil|mower|miler)\w*"#, "micromolar"),
        Repair("\(dilution)|grams", #"\bmilli ?(?!mol(e|es)\b)m[aeio]\w*"#, "millimolar"),
        Repair("\(dilution)|grams of", #"(?<=\d |half |five |two |one )(miler|miller|mower|more|mole|molie|molia|bowler|roller)\b"#, "molar"),
        Repair("^(dilute|dial|delete)", #"\b(µg|ug)\b"#, "µM"),
        Repair(resuspension, #"\b(µg|ug)( ?mil\w*)?\b"#, "µM"),
        Repair("^(dial|delete) .* to ", "^(dial|delete)", "dilute"),
        Repair(resuspension, #"\b(nano ?m(iles|oles|ules)|animals)\b"#, "nanomoles"),
        Repair(resuspension, #"\b(prime|primary)\b"#, "primer"),
        Repair(resuspension, #"^\D*(?=\d+ ?(nmol|nano))"#, "resuspend "),
        // Names.
        Repair("how much", #"\b(hundred|thousand|\d+) explore\b"#, "$1 x chlor"),
        Repair("how much", #"(?<=\bx )(cliff|clip|claw|core|clore)(?= for\b)"#, "chlor"),
        Repair("% gel|percent gel", #"^how much (?!agarose)(\w+ )?(for|per|is)?( a)? ?(?=[\d.])"#, "how much agarose for a "),
        Repair(buffer, #"\bx ?t ?(80|a|ae)\b"#, "x TAE"),
        Repair(buffer, #"\bx ?t ?(b|v|be|p|bee)\b"#, "x TBE"),
        Repair(buffer, #"\bfrom (\d+) ?(eggs|s|ex)\b"#, "from $1 x"),
        // Bench words in notes, reminders and names of timers.
        Repair(free, #"\bheat (shop|shot|stock|shocked)\b"#, "heat shock"),
        Repair(free, #"\b(super|soup)( for)? ?(agent|nagent|nathan|naden|nate?nt)\b"#, "supernatant"),
        Repair(free, #"\b(pallet|palette|pelic|pelt)\b"#, "pellet"),
        Repair(free, #"\b(?<=the )(jail|gym|jel|jell|jelly)\b"#, "gel"),
        Repair(free, #"\bin the (skin|spinner)\b"#, "in the spin"),
        Repair("timer", #"\b(?<=for the )location\b"#, "ligation"),
        Repair("timer", #"\b(?<=for the )(skin)\b"#, "spin"),
        Repair("^remind", #"\bplagues?\b"#, "plates"),
        // "Note" is short and easy to miss. A plain "no" never has a sentence after it.
        Repair(#"^(no|not|know|node|noted|move)\b,? (the|a|lane|line|tube|well|plate|sample|gel|i|it|we)( \S+){2,}"#,
            #"^(no|not|know|node|noted|move)\b,?"#, "note"),
        Repair("^note ", #"\b(tube|lane|well|plate|sample) for\b"#, "$1 4"),
    ]

    /// Nil if there is nothing to repair.
    static func repaired(_ text: String) -> String? {
        var result = text
        for repair in repairs {
            guard repair.context.isEmpty || matches(result, repair.context) else { continue }
            result = result.replacingOccurrences(
                of: repair.pattern, with: repair.result, options: [.regularExpression, .caseInsensitive])
        }
        return result == text ? nil : result
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
