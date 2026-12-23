import Foundation

/// Puts back what a recognizer often turns bench talk into, such as "heat shop" for "heat shock".
///
/// Only for speech, and only a suggestion: whatever comes out of here has to be asked about.
///
/// Units, reagents and names are compared by sound instead, in `SoundRepairs`. A pattern belongs here
/// only if that misses it.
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
        // ".8" is not 8.
        Repair("", #"(?<![\d.])\. ?(?=\d)"#, "0."),
        Repair("master ?mix", #"\b(aid|ate|egg)\b(?= reaction)"#, "8"),
        Repair("^split", #"\b1 ?2 ?(\d{1,2})[.]?$"#, "1 to $1"),
        // Units.
        Repair("^(dilute|dial|delete)", #"\b(µg|ug)\b"#, "µM"),
        Repair(resuspension, #"\b(µg|ug)( ?mil\w*)?\b"#, "µM"),
        Repair(resuspension, #"\b(nano ?m(iles|oles|ules)|animals)\b"#, "nanomoles"),
        Repair(resuspension, #"\b(prime|primary)\b"#, "primer"),
        Repair(resuspension, #"^\D*(?=\d+ ?(nmol|nano))"#, "resuspend "),
        // Names.
        Repair("how much", #"\b(hundred|thousand|\d+) explore\b"#, "$1 x chlor"),
        Repair(buffer, #"\bx ?t ?(80|a|ae)\b"#, "x TAE"),
        Repair(buffer, #"\bx ?t ?(b|v|be|p|bee)\b"#, "x TBE"),
        Repair(buffer, #"\bfrom (\d+) ?(eggs|s|ex)\b"#, "from $1 x"),
        // Bench words in notes, reminders and names of timers.
        Repair(free, #"\bheat (shop|shot|stock|shocked)\b"#, "heat shock"),
        Repair(free, #"\b(super|soup)( for)? ?(agent|nagent|nathan|naden|nate?nt)\b"#, "supernatant"),
        Repair(free, #"\b(pallet|palette|pelic|pelt)\b"#, "pellet"),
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
