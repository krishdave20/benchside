import SwiftUI

@testable import Benchside

/// Notes with gloves on, a card to send, staggered samples, questions to the Notebook, and the extras.
extension PictureScreen {
    static let later: [PictureScreen] = [
        PictureScreen(name: "glove-pad", atBench: true) { world in
            world.defaults.set("Tube 4 looks a bit cloudy", forKey: "note.draft")
            return GlovePad()
        },
        PictureScreen(name: "share-card") { world in
            ShareCardSheet(run: try TimerRun(name: "Heat block", program: PictureData.minutes(12), start: .now))
        },
        PictureScreen(name: "stagger") { _ in
            StaggerSheet(StaggerRequest(name: "Heat block", samples: 6, each: TimeSpan(10, .minutes))) { _ in }
        },
        PictureScreen(name: "stagger-clash") { world in
            world.defaults.set(60, forKey: "staggerGap")
            return StaggerSheet(StaggerRequest(name: nil, samples: 12, each: TimeSpan(5, .minutes))) { _ in }
        },
        PictureScreen(name: "step-why") { _ in
            VStack(alignment: .leading, spacing: 24) {
                WhyNote(why: "So nobody has to guess which is which later.")
                WhyNote(why: "So nobody has to guess which is which later.", isOpen: true)
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .foregroundStyle(Look.ink)
            .background { PageBackground() }
        },
        PictureScreen(name: "calculator-habit") { world in
            var form = CalculatorForm(.dilution, remembering: nil)
            var habits = Habits()
            for line in form.lines where Calculator.dilution.hasHabit(line.field) {
                let unit = line.units.first { ["X", "mL"].contains($0.symbol) }
                for _ in 0..<4 { habits.add(.init(number: 10, unit: unit?.symbol), for: "dilution/\(line.field.rawValue)/") }
            }
            habits.save(to: world.defaults)
            form.clear()
            return Pushed { CalculatorView(calculator: .dilution, lexicon: world.lexicon, form: form, defaults: world.defaults) }
        },
        strip("listening-strip"),
        strip("listening-strip-muted") { $0.setMuted(true) },
        strip("listening-strip-reply") { $0.submit(typed: "set a timer for 5 minutes") },
        PictureScreen(name: "listening-intro") { _ in ListeningIntro { _ in }.background { PageBackground() } },
        PictureScreen(name: "bottle-enzyme") { _ in
            let strength = try LabelConcentration(20, .unitsPerMicroliter)
            return StockEditor(draft: StockDraft(Stock(name: "Example enzyme", concentration: strength, expires: CalendarDay.today.adding(12))))
        },
        PictureScreen(name: "bench-session-where", atBench: true) { world in
            world.plates.put(try PictureData.plate(.filling))
            try world.startTimers()
            return Tabbed(tab: .bench) { BenchScreen(flow: world.flow, lexicon: world.lexicon, board: world.board) { _ in } }
        },
        asking("ask-notebook", "how much stock did I add"),
        asking("ask-notebook-none", "when did I use the microwave"),
        asking("search-notebook", "buffer"),
        PictureScreen(name: "fun-page") { world in
            let extras = Extras(defaults: world.defaults)
            extras[.fun] = true
            return Pushed { FunPage(extras: extras) }
        },
        PictureScreen(name: "fun-page-off", filling: .empty) { world in
            let extras = Extras(defaults: world.defaults)
            return Pushed { FunPage(extras: extras) }
        },
    ]

    /// The strip under a page, the way `RootView` puts it there.
    private static func strip(_ name: String, _ change: @escaping @MainActor @Sendable (VoiceFlow) -> Void = { _ in }) -> PictureScreen {
        PictureScreen(name: name, atBench: true, wait: .seconds(1)) { world in
            try world.startTimers()
            world.flow.setHandsFree(true)
            change(world.flow)
            return Tabbed(tab: .timers) {
                VStack(spacing: 0) {
                    TimersView(board: world.board)
                    ListeningStrip(flow: world.flow, showsReply: true) {}
                }
            }
        }
    }

    private static func asking(_ name: String, _ words: String) -> PictureScreen {
        PictureScreen(name: name) { world in
            Pushed { NotebookSearch(typed: words, lexicon: world.lexicon).background { PageBackground() } }
        }
    }
}
