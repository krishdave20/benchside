import Foundation

/// Words for what the parser understood, what it assumed and what it needs to ask.
struct IntentText {
    var calculations = CalculationText()

    private var quantities: QuantityText { calculations.quantities }

    // MARK: Issues and questions

    func issue(_ issue: ParseIssue) -> String {
        switch issue {
        case .ambiguousUnit(let heard, let candidates):
            Copy.text("issue.ambiguousUnit", heard, calculations.choices(candidates.map(plain)))
        case .possibleMishearing(let heard, let meant): Copy.text("issue.possibleMishearing", heard, meant)
        case .unusedNumber(let number): Copy.text("issue.unusedNumber", number)
        case .missingUnit(let number): Copy.text("issue.missingUnit", quantities.number(number))
        case .severalReagents(let names): Copy.text("issue.severalReagents", names.joined(separator: ", "))
        case .mismatchedUnits: Copy.text("issue.mismatchedUnits")
        case .missingDuration: Copy.text("issue.missingDuration")
        case .missingTime: Copy.text("issue.missingTime")
        case .missingCycles: Copy.text("issue.missingCycles")
        case .implausibleTemperature(let value):
            Copy.text("issue.implausibleTemperature", plain(.temperature(value)))
        case .repeatedWord(let word): Copy.text("issue.repeatedWord", word)
        case .assumedUnit(let heard, let value): Copy.text("issue.assumedUnit", heard, plain(value))
        case .assumedNumber(let number): Copy.text("issue.assumedNumber", quantities.number(number))
        case .assumedDilution(let factor): Copy.text("issue.assumedDilution", quantities.number(factor.baseValue))
        case .assumedStage: Copy.text("issue.assumedStage")
        case .assumedTimer: Copy.text("issue.assumedTimer")
        case .assumedProtocol: Copy.text("issue.assumedProtocol")
        case .assumedCorrection: Copy.text("issue.assumedCorrection")
        case .ambiguousTime: Copy.text("issue.ambiguousTime")
        case .reworded: Copy.text("issue.reworded")
        case .unknownWords(let words): Copy.text("issue.unknownWords", words.joined(separator: ", "))
        }
    }

    func ask(_ question: Conversation.Question) -> String {
        switch question.kind {
        case .newValue: return Copy.text("ask.newValue")
        case .sayAgain: return Copy.text(question.wasUnclear ? "ask.sayAgain.unclear" : "ask.sayAgain")
        case .missing(.chemicalForm(let options)):
            return Copy.text("ask.chemicalForm", calculations.choices(options))
        case .missing(.percentType): return Copy.text("ask.percentType")
        case .missing(.field(let field)):
            return Copy.lookup("ask.\(field.rawValue)").map { _ in Copy.text("ask.\(field.rawValue)") }
                ?? Copy.text("ask.other", calculations.name(field).lowercased())
        }
    }

    // MARK: What was understood

    func understood(_ intent: Intent) -> String {
        switch intent {
        case .startTimer(let program): return Copy.text("understood.timer", self.program(program))
        case .startNamedTimer(let name, let duration):
            let time = duration.map { plain(.time($0)) }
            return switch (name, time) {
            case (let name?, let time?): Copy.text("understood.timer.named", capitalized(name), time)
            case (nil, let time?): Copy.text("understood.timer", time)
            case (let name?, nil): Copy.text("understood.timer.noTime", capitalized(name))
            case (nil, nil): Copy.text("understood.timer.unnamed")
            }
        case .startTimers(let times):
            return times.map { understood(.startNamedTimer(name: $0.name, duration: $0.duration)) }.joined(separator: ". ")
        case .open(let page): return Copy.text("tab.\(page.rawValue)")
        case .day(let words): return words.map { Copy.text("understood.day.add", $0) } ?? Copy.text("understood.day")
        case .calculate(let request):
            return calculations.title(request.kind, reagent: request.reagent?.canonical)
        case .note(let text): return Copy.text("understood.note", text.isEmpty ? "..." : text)
        case .jot(.dump, let text):
            let words = text.split(whereSeparator: \.isWhitespace)
            guard words.count > 12 else { return Copy.text("understood.dump", text) }
            return Copy.text("understood.dump.long", words.prefix(8).joined(separator: " "), String(words.count))
        case .jot(let kind, let text): return Copy.text("understood.\(kind.rawValue)", text)
        case .lookUp(let question): return Copy.text("understood.lookUp", question.subject)
        case .readQuestions: return Copy.text("understood.readQuestions")
        case .correct(let text): return text
        case .command(let command):
            return capitalized(Copy.text("command.\(command.rawValue)"))
        case .startProtocol(let name): return Copy.text("understood.protocol", name)
        case .timeLeft(let name):
            return name.map { Copy.text("understood.timeLeft", $0) } ?? Copy.text("understood.timeLeft.any")
        case .stopTimer(let name):
            return name.map { Copy.text("understood.stop", $0) } ?? Copy.text("understood.stop.any")
        case .pauseTimer(let name):
            return name.map { Copy.text("understood.pause", $0) } ?? Copy.text("understood.pause.any")
        case .resumeTimer(let name):
            return name.map { Copy.text("understood.resume", $0) } ?? Copy.text("understood.resume.any")
        case .thing(let request): return request.name ?? ""
        case .remind(let reminder):
            let parts = [Optional(reminder.text), reminder.when.map(when)].compactMap(\.self)
            return Copy.text("understood.remind", parts.joined(separator: Copy.text("understood.join")))
        case .repeatCalculation(let volume): return plain(.volume(volume))
        case .unrecognized(let text): return text
        }
    }

    /// Why nothing happened. Each line has to be true for this version of the app.
    func notBuilt(_ intent: Intent) -> String {
        switch intent {
        case .note, .jot: Copy.text("later.notes")
        case .readQuestions: Copy.text("later.notes")
        case .lookUp: Copy.text("reference.missing")
        case .startProtocol: Copy.text("later.protocols")
        case .remind: Copy.text("later.reminders")
        case .calculate: Copy.text("later.masterMix")
        case .command(.undo): Copy.text("kept.undoNothing")
        case .command(.count): Copy.text("later.tally")
        case .command(.lastEntry): Copy.text("later.log")
        case .command: Copy.text("later.protocols")
        default: Copy.text("later.timers")
        }
    }

    // MARK: Pieces

    private func plain(_ value: RecordedValue) -> String { quantities.screen(value, field: .volume) }

    private func capitalized(_ text: String) -> String { text.prefix(1).uppercased() + text.dropFirst() }

    private func program(_ program: TimerProgram) -> String {
        let join = Copy.text("understood.join")
        return program.stages.map { stage in
            let steps = stage.steps.map { step in
                let time = step.duration.map { plain(.time($0)) } ?? Copy.text("understood.hold")
                return [step.temperature.map { plain(.temperature($0)) }, time].compactMap(\.self).joined(separator: " ")
            }.joined(separator: join)
            return stage.repeats > 1 ? Copy.text("understood.cycles", String(stage.repeats), steps) : steps
        }.joined(separator: join)
    }

    private func when(_ when: Reminder.When) -> String {
        let join = Copy.text("understood.join")
        switch when {
        case .after(let time): return Copy.text("understood.reminder.after", plain(.time(time)))
        case .every(let time, let times):
            let every = Copy.text("understood.reminder.every", plain(.time(time)))
            return [every, times.map { Copy.text("understood.reminder.times", String($0)) }]
                .compactMap(\.self).joined(separator: join)
        case .at(let clock, let day):
            let minutes = clock.minute < 10 ? "0\(clock.minute)" : String(clock.minute)
            let time = ["\(clock.hour):\(minutes)", clock.period?.rawValue].compactMap(\.self).joined(separator: " ")
            return [time, day.map { Copy.text("understood.reminder.\($0.rawValue)") }]
                .compactMap(\.self).joined(separator: join)
        }
    }
}
