import SwiftUI

@testable import Benchside

/// The helpers at the bench, the shelf, the records, and what looks after the app itself.
extension PictureScreen {
    static let newTools: [PictureScreen] = [
        PictureScreen(name: "bench-pins") { world in
            let bottle = world.stocks.items.first?.id.uuidString ?? ""
            world.defaults.set("calculator:dilution,bottle:\(bottle),protocol:\(world.example.id.uuidString)", forKey: PinList.key)
            return Tabbed(tab: .bench) { BenchScreen(flow: world.flow, lexicon: world.lexicon, board: world.board) { _ in } }
        },
        PictureScreen(name: "math") { _ in Pushed { BenchMathView() } },
        PictureScreen(name: "math-result") { _ in Pushed { BenchMathView(line: "2 mg/mL × 3 mL") } },
        PictureScreen(name: "count") { _ in Pushed { CountView() } },
        PictureScreen(name: "rotor") { _ in Pushed { RotorView() } },
        PictureScreen(name: "rotor-result") { world in
            world.defaults.set("24", forKey: "rotorPlaces")
            return Pushed { RotorView(tubes: "7") }
        },
        PictureScreen(name: "plates-empty", filling: .empty) { _ in Pushed { PlatesPage() } },
        PictureScreen(name: "plates") { world in
            for stage in [PlateSheet.Stage.setup, .painting, .filling] { world.plates.put(try PictureData.plate(stage)) }
            return Pushed { PlatesPage() }
        },
        plate(.setup), plate(.painting), plate(.filling),
        PictureScreen(name: "mastermix-next") { world in
            world.mixes.put(PictureData.mix())
            return Pushed { MasterMixView() }
        },
        PictureScreen(name: "mixes-empty", filling: .empty) { _ in Pushed { MasterMixView() } },
        PictureScreen(name: "mixes") { world in
            // Nothing is half ticked, so the list shows.
            for name in ["Example mix 1", "Example mix 2"] {
                var mix = PictureData.mix()
                (mix.name, mix.isMixing) = (name, false)
                world.mixes.put(mix)
            }
            return Pushed { MasterMixView() }
        },
        PictureScreen(name: "plate-labels") { world in
            let sheet = try PictureData.plate(.setup)
            world.plates.put(sheet)
            return Pushed { PlateLabelsView(id: sheet.id) }
        },
        PictureScreen(name: "bottle-expiry") { world in
            let strength = try LabelConcentration(20, .unitsPerMicroliter)
            world.stocks.put(Stock(name: "Example enzyme", concentration: strength, expires: CalendarDay.today.adding(12)))
            return Pushed { StocksView(lexicon: world.lexicon) }
        },
        PictureScreen(name: "search-kits") { world in Pushed { NotebookSearch(typed: "example", lexicon: world.lexicon) } },
        PictureScreen(name: "bench-where") { world in
            world.plates.put(try PictureData.plate(.filling))
            return Tabbed(tab: .bench) { BenchScreen(flow: world.flow, lexicon: world.lexicon, board: world.board) { _ in } }
        },
    ]

    private static func plate(_ stage: PlateSheet.Stage) -> PictureScreen {
        PictureScreen(name: "plate-\(stage.rawValue)") { world in
            let sheet = try PictureData.plate(stage)
            world.plates.put(sheet)
            return Pushed { PlatePage(id: sheet.id) }
        }
    }

    static let shelf: [PictureScreen] = [
        PictureScreen(name: "stocks-tool") { world in Pushed { StocksView(lexicon: world.lexicon) } },
        PictureScreen(name: "kits") { _ in Pushed { KitsView() } },
        PictureScreen(name: "kits-empty", filling: .empty) { _ in Pushed { KitsView() } },
        PictureScreen(name: "kit-edit") { world in KitEditor(draft: world.lab.kits.items.first.map { KitDraft($0) } ?? KitDraft()) },
        PictureScreen(name: "low") { _ in Pushed { LowListView() } },
        PictureScreen(name: "low-empty", filling: .empty) { _ in Pushed { LowListView() } },
        PictureScreen(name: "recipes") { world in Pushed { RecipesView(lexicon: world.lexicon) } },
        PictureScreen(name: "recipes-empty", filling: .empty) { world in Pushed { RecipesView(lexicon: world.lexicon) } },
        PictureScreen(name: "recipe") { world in
            let recipe = world.lab.recipes.items.first
            return Pushed {
                if let recipe { RecipePage(id: recipe.id, volume: recipe.volume, lexicon: world.lexicon) { _ in } }
            }
        },
        PictureScreen(name: "stocks-marks") { world in
            var kan = Stock(name: "Example antibiotic", concentration: try LabelConcentration(50, .milligramsPerMilliliter), location: world.locations.list.all.first?.id)
            for day in [-9, -4, -1] { kan = kan.thawed(on: CalendarDay.today.adding(day)) }
            kan.thawLimit = 3
            world.stocks.put(kan)
            world.lab.runningLow(kan.name, from: kan)
            world.stocks.put(Stock(name: "Example medium", made: .today))
            return Pushed { StocksView(lexicon: world.lexicon) }
        },
        PictureScreen(name: "low-bottle") { world in
            let kan = Stock(name: "Example antibiotic", concentration: try LabelConcentration(50, .milligramsPerMilliliter), location: world.locations.list.all.first?.id)
            world.lab.runningLow(kan.name, from: kan)
            return Pushed { LowListView() }
        },
        PictureScreen(name: "recipe-made") { world in
            guard let recipe = world.lab.recipes.items.first else { return EmptyView() }
            let check = world.lab.check(recipe, shelf: world.stocks, lexicon: world.lexicon)
            return ScrollView { MadeIt(recipe: recipe, check: check, volume: recipe.volume, made: .constant(UUID())).padding(20) }
                .background { PageBackground() }
        },
        PictureScreen(name: "low-got") { _ in
            var offer = UndoOffer(words: Copy.text("low.removed", "Example antibiotic")) {}
            offer.next = .init(words: Copy.text("low.got.bottle")) {}
            return Pushed { LowListView().offersUndo(.constant(offer)) }
        },
        PictureScreen(name: "bottle-plain") { _ in StockEditor(draft: StockDraft(name: "Example medium", initials: "AT")) },
        PictureScreen(name: "kit-new") { _ in KitEditor(draft: KitDraft()) },
        PictureScreen(name: "box-kit") { world in
            let box = Location(name: "Example box", kind: .box, grid: GridShape(rows: 4, columns: 4))
            world.locations.put(box)
            world.stocks.put(Stock(name: "Example medium", location: box.id, spot: Well(row: 0, column: 0)))
            world.lab.kits.put(ReagentKit(name: "Example kit", location: box.id, spot: Well(row: 1, column: 2)))
            world.lab.kits.put(ReagentKit(name: "Another kit", location: box.id))
            return Pushed { LocationPage(id: box.id) { _ in } }
        },
        PictureScreen(name: "recipe-edit") { world in
            RecipeEditor(draft: world.lab.recipes.items.first.map { RecipeDraft($0) } ?? RecipeDraft())
        },
        PictureScreen(name: "labels") { world in
            world.defaults.set("Sample", forKey: "labels.name")
            world.defaults.set("24", forKey: "labels.last")
            return Pushed { TubeLabelsView() }
        },
        PictureScreen(name: "labels-empty", filling: .empty) { _ in Pushed { TubeLabelsView() } },
    ]

    static let records: [PictureScreen] = [
        PictureScreen(name: "recap") { _ in Pushed { RecapView() } },
        PictureScreen(name: "recap-empty", filling: .empty) { _ in Pushed { RecapView() } },
        PictureScreen(name: "compare") { world in
            let first = try world.run(steps: 2)
            try world.desk.note(first, "Used the new tubes")
            try world.desk.finish(first)
            let second = try world.run(steps: 1)
            try world.desk.skip(second)
            try world.desk.note(second, "Room was warm")
            try world.desk.finish(second)
            return Pushed { CompareView(id: second) }
        },
        PictureScreen(name: "session-pdf") { world in
            ScrollView { PaperPreview(paper: SessionPaper().paper(world.pastSession)).padding(16) }.background { PageBackground() }
        },
        PictureScreen(name: "methods") { world in Pushed { MethodsView(id: world.pastSession.id) } },
        PictureScreen(name: "meeting") { world in
            let meeting = world.week.comingMeetings.first
            return Pushed { if let meeting { MeetingView(id: meeting.id) } }
        },
        PictureScreen(name: "questions") { _ in Pushed { QuestionsView() } },
        PictureScreen(name: "question") { world in
            let question = world.week.openQuestions.first
            return Pushed { if let question { QuestionPage(id: question.id) } }
        },
        PictureScreen(name: "thaw") { world in
            world.dayBook.change { $0.toggle(world.example.id) }
            world.thaw.change { list in
                list.isOn = true
                list.toggle(world.example.content.materials[0], in: world.example.id)
            }
            return ThawSheet()
        },
    ]

    static let keeping: [PictureScreen] = [
        PictureScreen(name: "backup") { world in
            world.defaults.set(Date.now.addingTimeInterval(-3 * 24 * 3600).timeIntervalSinceReferenceDate, forKey: "backup.lastSaved")
            return Pushed { BackupPage() }
        },
        PictureScreen(name: "backup-never", filling: .empty) { _ in Pushed { BackupPage() } },
        PictureScreen(name: "backup-restore") { _ in
            let (file, here) = try (PictureData.backup("Example"), Backup(app: BackupFixtures.version, made: .now))
            return RestoreSheet(backup: file, comparison: BackupComparison(file, here: here))
        },
        PictureScreen(name: "calendars-off") { _ in Pushed { CalendarsPage() } },
        PictureScreen(name: "calendars", wait: .seconds(1)) { world in
            Task { await world.calendar.turnOn() }
            return Pushed { CalendarsPage() }
        },
        PictureScreen(name: "calendar-event", wait: .seconds(1)) { world in
            Task { await world.calendar.turnOn() }
            return EventPicker { _ in }
        },
        PictureScreen(name: "shake") { _ in TellSheet() },
        PictureScreen(name: "settings-shake") { _ in Pushed { TellPage() } },
        PictureScreen(name: "report") { _ in Pushed { ReportPage() } },
    ]
}
