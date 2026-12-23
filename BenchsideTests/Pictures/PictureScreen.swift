import SwiftUI
import Testing

@testable import Benchside

/// One screen, and what it needs to look like it does in use.
struct PictureScreen: Sendable, CustomTestStringConvertible {
    let name: String
    var filling = PictureWorld.Filling.full
    var atBench = false
    /// Some pages read a file first.
    var wait = Duration.milliseconds(500)
    let view: @MainActor @Sendable (PictureWorld) throws -> any View

    var testDescription: String { name }

    @MainActor func make() throws -> AnyView {
        let world = try PictureWorld(filling, atBench: atBench)
        return world.around(AnyView(try view(world)).environment(\.atBench, atBench))
    }

    static let all = tabs + tools + protocols + notebook + places + settings + newTools + shelf + records + keeping + later + pasting + planning
}

/// A page the way it looks when it was opened from another one.
struct Pushed<Page: View>: View {
    @ViewBuilder let page: Page
    // Any kind of link can go on it. With a path of numbers, the page's own links would look switched off.
    @State private var path = NavigationPath([0])

    var body: some View {
        NavigationStack(path: $path) {
            Color.clear.navigationDestination(for: Int.self) { _ in page }
        }
    }
}

/// The tab bar with one real tab, so a page has the room it has in the app.
struct Tabbed<Page: View>: View {
    @State var tab: AppTab
    @ViewBuilder let page: Page
    private static var tabs: [(AppTab, String, String)] {
        [
            (.bench, "tab.bench", "flask.fill"), (.timers, "tab.timers", "timer"),
            (.protocols, "tab.protocols", "list.clipboard.fill"), (.notebook, "tab.notebook", "book.closed.fill"),
            (.settings, "tab.settings", "gearshape.fill"),
        ]
    }

    var body: some View {
        TabView(selection: $tab) {
            ForEach(Self.tabs, id: \.0) { item, title, symbol in
                Group { if item == tab { page } else { Color.clear } }
                    .tabItem { Label(Copy.text(title), systemImage: symbol) }
                    .tag(item)
            }
        }
    }
}

extension PictureScreen {
    fileprivate static let tabs: [PictureScreen] = [
        PictureScreen(name: "bench-home") { world in
            Tabbed(tab: .bench) { BenchScreen(flow: world.flow, lexicon: world.lexicon, board: world.board) { _ in } }
        },
        PictureScreen(name: "bench-home-fun") { world in
            let extras = Extras(defaults: world.defaults)
            extras[.fun] = true
            return Tabbed(tab: .bench) {
                BenchScreen(flow: world.flow, lexicon: world.lexicon, board: world.board, extras: extras) { _ in }
            }
        },
        PictureScreen(name: "bench-session", atBench: true) { world in
            try world.startTimers()
            return Tabbed(tab: .bench) { BenchScreen(flow: world.flow, lexicon: world.lexicon, board: world.board) { _ in } }
        },
        PictureScreen(name: "timers") { world in
            try world.startTimers()
            return Tabbed(tab: .timers) { TimersView(board: world.board) }
        },
        PictureScreen(name: "timers-empty", filling: .empty) { world in
            Tabbed(tab: .timers) { TimersView(board: world.board) }
        },
        PictureScreen(name: "protocols") { _ in Tabbed(tab: .protocols) { ProtocolsView() } },
        PictureScreen(name: "protocols-empty", filling: .empty) { _ in Tabbed(tab: .protocols) { ProtocolsView() } },
        notebook("notebook", .sessions), notebook("notebook-empty", .sessions, .empty),
        notebook("notebook-notes", .notes), notebook("notebook-notes-empty", .notes, .empty),
        notebook("notebook-meetings", .meetings), notebook("notebook-meetings-empty", .meetings, .empty),
        notebook("notebook-stocks", .stocks), notebook("notebook-stocks-empty", .stocks, .empty),
        PictureScreen(name: "settings") { world in
            Tabbed(tab: .settings) { SettingsView(voices: world.voices, lexicon: world.lexicon) { _ in } }
        },
    ]

    private static func notebook(_ name: String, _ divider: NotebookDivider, _ filling: PictureWorld.Filling = .full) -> PictureScreen {
        PictureScreen(name: name, filling: filling) { world in
            Tabbed(tab: .notebook) { NotebookView(lexicon: world.lexicon, divider: divider) }
        }
    }

    fileprivate static let tools: [PictureScreen] = [
        PictureScreen(name: "tools") { world in NavigationStack { ToolsView().homePages(lexicon: world.lexicon) } },
        PictureScreen(name: "tools-group") { _ in Pushed { CalculatorGroupPage(group: .solutions) } },
        PictureScreen(name: "calculator-empty") { world in
            Pushed { CalculatorView(calculator: .dilution, lexicon: world.lexicon, defaults: world.defaults) }
        },
        PictureScreen(name: "calculator-result") { world in
            let form = Self.filledDilution
            return Pushed { CalculatorView(calculator: .dilution, lexicon: world.lexicon, form: form, defaults: world.defaults) }
        },
        PictureScreen(name: "mastermix") { _ in Pushed { MasterMixView() } },
        PictureScreen(name: "pipettes") { _ in Pushed { PipettesView() } },
        PictureScreen(name: "book", wait: .seconds(2)) { world in Pushed { ReferencePage(lexicon: world.lexicon) } },
        PictureScreen(name: "book-chapter") { world in
            let book = try Reference.bundled(lexicon: world.lexicon)
            return Pushed { ReferenceChapterPage(kind: .element, entries: book.entries.filter { $0.kind == .element }) }
        },
        PictureScreen(name: "book-entry") { world in
            let book = try Reference.bundled(lexicon: world.lexicon)
            let entry = book.entries.first { $0.kind == .element }
            return Pushed { if let entry { ReferenceEntryPage(entry: entry) } }
        },
    ]

    /// 100X to 1X in 10 mL, whatever the phone writes numbers like.
    @MainActor private static var filledDilution: CalculatorForm {
        var form = CalculatorForm(.dilution, remembering: nil)
        for line in form.lines {
            switch line.field {
            case .stockConcentration, .targetConcentration:
                if let fold = line.units.first(where: { $0.symbol == "X" }) { form.setUnit(fold, for: line) }
                form.setText(line.field == .stockConcentration ? "100" : "1", for: line.field)
            default:
                if let milliliters = line.units.first(where: { $0.symbol == "mL" }) { form.setUnit(milliliters, for: line) }
                form.setText("10", for: line.field)
            }
        }
        return form
    }

    fileprivate static let protocols: [PictureScreen] = [
        PictureScreen(name: "protocol-page") { world in
            Pushed { ProtocolPage(id: world.example.id, path: .constant([])) { _ in } }
        },
        PictureScreen(name: "protocol-get-out") { world in
            try world.addMaterials()
            return PlanSheet(title: Copy.text("getout.open")) { GetOutRows(source: .saved(world.example.id)) }
        },
        PictureScreen(name: "protocol-materials") { world in
            try world.addMaterials()
            return Pushed {
                ScrollView { MaterialsCard(materials: world.protocols[world.example.id]?.content.materials ?? [], protocolID: world.example.id).padding(20) }
                    .background { PageBackground() }.foregroundStyle(Look.ink)
            }
        },
        PictureScreen(name: "protocol-done-low", atBench: true) { world in
            FollowView(id: try world.finishedRun())
        },
        PictureScreen(name: "protocol-past-bottles") { world in
            let run = try world.finishedRun()
            return Pushed { PastRunPage(id: run) }
        },
        PictureScreen(name: "protocol-add") { _ in QuickAddView { _ in } },
        PictureScreen(name: "protocol-ready-made") { _ in StarterBrowser { _ in } },
        PictureScreen(name: "protocol-check") { _ in
            NavigationStack { StepCheckView(draft: ProtocolDraft(PictureData.pasted), name: "Example to check") { _ in } }
        },
        PictureScreen(name: "protocol-edit") { world in ProtocolEditor(id: world.example.id, content: world.example.content) },
        PictureScreen(name: "protocol-ready") { world in
            let run = try world.run()
            return BeforeStartSheet(id: run)
        },
        PictureScreen(name: "protocol-follow-first") { world in
            let run = try world.run()
            return FollowView(id: run)
        },
        PictureScreen(name: "protocol-follow-timer", atBench: true) { world in
            let run = try world.run(steps: 1)
            return FollowView(id: run)
        },
        PictureScreen(name: "protocol-page-help") { world in
            let id = try world.protocols.add(PictureData.wordy)
            return Pushed { ProtocolPage(id: id, path: .constant([])) { _ in } }
        },
        PictureScreen(name: "protocol-follow-help") { world in
            FollowView(id: try world.wordyRun(steps: 0))
        },
        PictureScreen(name: "protocol-follow-range") { world in
            FollowView(id: try world.wordyRun(steps: 1))
        },
        PictureScreen(name: "reminders") { world in
            world.reminders.restore(PlannedReminder(words: "Take the plates out", at: PlannedReminder.tomorrowAtNine().at))
            world.reminders.restore(PlannedReminder(words: "Read the OD", at: .now.addingTimeInterval(1800), gap: 1800, times: 6))
            return ReminderSheet()
        },
        PictureScreen(name: "reminder-time-course") { _ in
            ReminderEditor(item: PlannedReminder(words: "Read the OD", at: .now.addingTimeInterval(1800), gap: 1800, times: 6), isNew: false)
        },
    ]

    fileprivate static let notebook: [PictureScreen] = [
        PictureScreen(name: "session-page") { world in Pushed { SessionView(id: world.pastSession.id) } },
        PictureScreen(name: "note") { _ in NoteSheet() },
        PictureScreen(name: "wrap-up", atBench: true) { world in
            try world.startTimers()
            return WrapUpView(stage: .asking, timers: world.board.timers) { _ in }
        },
        PictureScreen(name: "wrap-up-done") { world in
            WrapUpView(stage: .ended(world.pastSession), timers: world.board.timers) { _ in }
        },
    ]

    fileprivate static let places: [PictureScreen] = [
        PictureScreen(name: "locations") { _ in Pushed { LocationsView() } },
        PictureScreen(name: "locations-empty", filling: .empty) { _ in Pushed { LocationsView() } },
        PictureScreen(name: "location-freezer") { world in Pushed { LocationPage(id: world.freezer.id) { _ in } } },
        PictureScreen(name: "location-box") { world in Pushed { LocationPage(id: world.box.id) { _ in } } },
        PictureScreen(name: "location-edit") { world in LocationEditor(draft: LocationDraft(world.box)) },
        PictureScreen(name: "place-picker") { _ in NavigationStack { PlacePicker(selection: Place(), thing: nil) { _ in } } },
        PictureScreen(name: "place-picker-box") { world in
            NavigationStack { PlacePicker(selection: Place(world.box.id), thing: nil) { _ in } }
        },
        PictureScreen(name: "where-is-it") { world in
            let bottle = world.stocks.items.first { $0.place.location == world.box.id }
            return WhereIsIt(name: bottle?.name ?? "", place: bottle?.place ?? Place())
        },
        PictureScreen(name: "bottle-new") { _ in StockEditor(draft: StockDraft(initials: "SE")) },
        PictureScreen(name: "bottle-edit") { world in
            let bottle = world.stocks.items.first { $0.place.location == world.box.id }
            return StockEditor(draft: bottle.map { StockDraft($0) } ?? StockDraft())
        },
    ]

    fileprivate static let settings: [PictureScreen] = [
        PictureScreen(name: "settings-account") { _ in Pushed { AccountPage() } },
        PictureScreen(name: "settings-account-new", filling: .empty) { _ in Pushed { AccountPage() } },
        PictureScreen(name: "settings-account-delete") { _ in Pushed { DeleteAccountPage() } },
        PictureScreen(name: "settings-steps") { _ in Pushed { StepsPage() } },
        PictureScreen(name: "settings-look") { _ in Pushed { LookPage() } },
        PictureScreen(name: "settings-voice") { world in Pushed { VoicePicker(voices: world.voices) } },
        PictureScreen(name: "settings-about") { _ in Pushed { AboutErlen() } },
        PictureScreen(name: "settings-features") { _ in Pushed { FeaturesPage() } },
        PictureScreen(name: "settings-howto") { _ in Pushed { HowToPage() } },
        PictureScreen(name: "settings-howto-voice") { _ in Pushed { HowToPartPage(part: .voice) { _ in } } },
        PictureScreen(name: "settings-howto-day") { _ in Pushed { HowToPartPage(part: .day) { _ in } } },
        PictureScreen(name: "settings-news") { _ in Pushed { NewsPage() } },
        PictureScreen(name: "settings-units") { _ in Pushed { UnitsPage() } },
        PictureScreen(name: "fun-friends") { _ in Pushed { FriendsPage() } },
        PictureScreen(name: "fun-bingo") { _ in Pushed { BingoPage() } },
        PictureScreen(name: "fun-game") { _ in Pushed { RotorGamePage() } },
        PictureScreen(name: "fun-tips") { _ in Pushed { TipJarPage() } },
        PictureScreen(name: "fun-excuses") { _ in Pushed { ExcusePage() } },
        PictureScreen(name: "fun-stamp") { _ in Pushed { StampPage() } },
        PictureScreen(name: "fun-send-off") { _ in Pushed { SendOffPage() } },
    ] + Onboarding.Step.allCases.map(welcome)

    private static func welcome(_ step: Onboarding.Step) -> PictureScreen {
        PictureScreen(name: "welcome-\(step.rawValue + 1)-\(step)", filling: .empty) { _ in
            Onboarding(profile: Profile(name: "Sam Example"), step: step)
        }
    }
}
