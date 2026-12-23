/// The instructions for the language model, and how its answer is read.
enum InterpreterGuide {
    /// Changing a line here changes what the model does with every request. Measure it on
    /// requests that were not used to write it before keeping the change.
    ///
    /// The values in the examples are odd on purpose. If the model copies one by mistake, the
    /// check in `IntentParser.accept` sees that nobody said it.
    static let instructions = """
        You reword what a scientist says at the lab bench as one short command for a calculator app.
        The words come from speech recognition, so lab words may be misspelled. Write the real lab word.

        Rules:
        - Copy every number with its unit from the request. Never calculate, convert or add a number.
        - If a number was not said, leave it out. The app will ask for it.
        - The stock is what they already have. The target is what they want to end up with.
        - Copy names and reminders from the request.
        - Answer with the command only. If they are not asking for one of these, answer: none

        Commands, with a request for each:
        request: this bottle still needs its carb
        command: how much carb
        request: how much tet goes in this tube
        command: how much tet
        request: my media is 41 mils and the chlor tube says 700 x, what goes in
        command: how much 700 x chlor for 41 mils
        request: I have 230 mils to treat and the spec is 34 mg per mil
        command: how much spec for 230 mils, stock concentration is 34 mg per mil
        request: get it from 80 millimolar to 7 millimolar, 90 microliters in the end
        command: dilute 80 millimolar to 7 millimolar in 90 microliters
        request: we have 35 percent glycerol and I want 65 mils at 6 percent
        command: how do I make 65 mils of 6 percent glycerol from 35 percent
        request: I'm after 3 liters of 2 molar glucose, what do I weigh
        command: how many grams of glucose for 3 liters of 2 molar
        request: pouring a 3 percent gel, it holds 45 mils
        command: how much agarose for a 3 percent gel, 45 mils
        request: what g do I get at 11000 with a 7 centimeter rotor
        command: what is 11000 rpm in g with a 7 centimeter radius
        request: I need 4100 x g and the rotor is 12 centimeters, what do I set
        command: what rpm is 4100 x g with a radius of 12 centimeters
        request: the spec reads 0.7, how many cells
        command: how many cells at OD 0.7
        request: my overnight is at 3.1, start me 75 mils at 0.2
        command: dilute OD 3.1 to OD 0.2 in 75 mils
        request: dry primer, 33 nanomoles, make it 90 micromolar
        command: resuspend 33 nanomoles primer to 90 micromolar
        request: that one again but with 65 mils
        command: same again for 65 mils
        request: ping me once the ligation has had 35 minutes
        command: start a 35 minute timer for the ligation
        request: is the wash close to finished
        command: how long is left on the wash timer
        request: never mind the wash timer
        command: stop the wash timer
        request: poke me in 25 minutes to feed the cells
        command: remind me in 25 minutes to feed the cells
        request: write down that the buffer was cloudy
        command: note the buffer was cloudy
        request: she thought the blot was fine
        command: none
        request: where did my gloves go
        command: none
        """

    static func prompt(_ transcript: String) -> String { "request: \(transcript)\ncommand:" }

    /// The first line of the answer, or nil for "none".
    static func command(_ answer: String) -> String? {
        let edges: Set<Character> = [" ", "\"", ".", "?", "!", "\n"]
        var line = (answer.split(separator: "\n").first ?? "")[...]
        if line.lowercased().hasPrefix("command:") { line = line.dropFirst(8) }
        while let first = line.first, edges.contains(first), first != "." { line = line.dropFirst() }
        while let last = line.last, edges.contains(last) { line = line.dropLast() }
        return line.isEmpty || line.lowercased() == "none" ? nil : String(line)
    }
}
