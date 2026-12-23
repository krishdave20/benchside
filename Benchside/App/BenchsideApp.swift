import Lexicon
import SwiftUI

/// The whole app, from its files to its tabs. `ErlenApp` makes one at launch, and a new one after a
/// restore, so that everything is read from the files again.
struct BenchsideApp: View {
    /// `@State` keeps one flow alive for as long as the app runs. A plain property would be
    /// rebuilt whenever SwiftUI makes the struct again.
    @State private var flow: VoiceFlow?
    @State private var voices: VoiceCatalog
    @State private var board: TimerBoard
    @State private var log: SessionLog
    @State private var topics: TopicBook
    @State private var week: MyWeek
    @State private var calendar: CalendarBook
    @State private var stocks: ItemKeeper<Stock>
    @State private var locations: LocationBook
    @State private var lab: LabThings
    @State private var pipettes: ItemKeeper<Pipette>
    @State private var tubes: ItemKeeper<Tube>
    @State private var mixes: ItemKeeper<MixSheet>
    @State private var plates: ItemKeeper<PlateSheet>
    @State private var profile: ProfileKeeper
    @State private var protocols: ItemKeeper<SavedProtocol>
    @State private var desk: ProtocolDesk
    @State private var inbox = ProtocolInbox()
    @State private var guide: StepGuide
    @State private var speaking: SpeakingUp?
    @State private var cues: TimerCues
    @State private var dayBook: DayBook
    @State private var leaving: LeavingBook
    @State private var thaw: ThawBook
    @State private var live = LiveTimerBoard(port: LivePort.make())
    @State private var reminders: ReminderBook
    @State private var shelf = StarterShelf.bundled()
    @State private var door: AlertDoor
    @State private var materials: MaterialDesk?
    private let lexicon: LabLexicon?

    init() {
        // Loaded once and shared, because reading the file takes a moment.
        let lexicon = try? LabLexicon.bundled()
        self.lexicon = lexicon
        // Ahead of the first question, and off the main thread.
        Task.detached(priority: .utility) { _ = BundledBook.shared }
        let voices = VoiceCatalog()
        _voices = State(initialValue: voices)
        let flow = lexicon.map { Self.makeFlow(voices: voices, lexicon: $0) }
        _flow = State(initialValue: flow)
        let store = (try? TimerStore.container(inMemory: Self.isForScreenshots)).map { TimerStore(container: $0) }
        // Without any alerts in a picture run: its empty board would clear the ones really waiting.
        let door = AlertDoor()
        _door = State(initialValue: door)
        let alerts: any AlertScheduling & ThawAlerting & ReminderAlerting = PictureRun.isOn ? NoAlerts() : NotificationAlerts(door: door)
        // Places are kept for the thaw reminder and the other reminders.
        let board = TimerBoard(alerts: alerts, store: store, reserved: 1 + ReminderList.mostAlerts)
        _board = State(initialValue: board)
        let log = SessionLog(
            sessions: (try? ItemFile.sessions.container(inMemory: Self.isForScreenshots)).map { ItemStore(container: $0) },
            notes: (try? ItemFile.notes.container(inMemory: Self.isForScreenshots)).map { ItemStore(container: $0) })
        _log = State(initialValue: log)
        let topicStore = (try? ItemFile.topics.container(inMemory: Self.isForScreenshots)).map { ItemStore<Topic>(container: $0) }
        _topics = State(initialValue: TopicBook(keeper: ItemKeeper(store: topicStore), log: log))
        let week = MyWeek(
            log: log,
            marks: (try? ItemFile.noteMarks.container(inMemory: Self.isForScreenshots)).map { ItemStore(container: $0) },
            meetings: (try? ItemFile.meetings.container(inMemory: Self.isForScreenshots)).map { ItemStore(container: $0) },
            drafts: (try? ItemFile.methods.container(inMemory: Self.isForScreenshots)).map { ItemStore(container: $0) })
        _week = State(initialValue: week)
        let calendar = CalendarBook(reader: EventKitReader(), week: week)
        _calendar = State(initialValue: calendar)
        let stockStore = (try? ItemFile.stocks.container(inMemory: Self.isForScreenshots)).map { ItemStore<Stock>(container: $0) }
        let stocks = ItemKeeper(store: stockStore)
        _stocks = State(initialValue: stocks)
        let lab = LabThings(inMemory: Self.isForScreenshots)
        _lab = State(initialValue: lab)
        let pipetteStore = (try? ItemFile.pipettes.container(inMemory: Self.isForScreenshots)).map { ItemStore<Pipette>(container: $0) }
        _pipettes = State(initialValue: ItemKeeper(store: pipetteStore))
        let tubeStore = (try? ItemFile.tubes.container(inMemory: Self.isForScreenshots)).map { ItemStore<Tube>(container: $0) }
        _tubes = State(initialValue: ItemKeeper(store: tubeStore))
        let mixStore = (try? ItemFile.mixes.container(inMemory: Self.isForScreenshots)).map { ItemStore<MixSheet>(container: $0) }
        let mixes = ItemKeeper(store: mixStore)
        _mixes = State(initialValue: mixes)
        let plateStore = (try? ItemFile.plates.container(inMemory: Self.isForScreenshots)).map { ItemStore<PlateSheet>(container: $0) }
        let plates = ItemKeeper(store: plateStore)
        _plates = State(initialValue: plates)
        let places = (try? ItemFile.locations.container(inMemory: Self.isForScreenshots)).map { ItemStore<Location>(container: $0) }
        // Everything that can be kept somewhere is listed here, so deleting a location reaches it.
        let locations = LocationBook(keeper: ItemKeeper(store: places), holders: [stocks, lab.kits])
        _locations = State(initialValue: locations)
        let profile = ProfileKeeper()
        _profile = State(initialValue: profile)
        let helper = BenchHelper(board: board, log: log, week: week)
        flow?.carryOut = { helper.carryOut($0) }
        flow?.takeBackLast = { helper.takeBack }
        let protocolStore = (try? ItemFile.protocols.container(inMemory: Self.isForScreenshots)).map { ItemStore<SavedProtocol>(container: $0) }
        let protocols = ItemKeeper(store: protocolStore)
        _protocols = State(initialValue: protocols)
        let runStore = (try? ItemFile.runs.container(inMemory: Self.isForScreenshots)).map { ItemStore<FollowedRun>(container: $0) }
        let desk = ProtocolDesk(runs: runStore, library: protocols, timers: board, log: log)
        _desk = State(initialValue: desk)
        let dayBook = DayBook(library: protocols, desk: desk, board: board)
        _dayBook = State(initialValue: dayBook)
        helper.day = DayTalk(book: dayBook)
        helper.open = { door.page = $0 }
        let thaw = ThawBook(book: dayBook, alerts: alerts)
        _thaw = State(initialValue: thaw)
        let reminders = ReminderBook(alerts: alerts)
        dayBook.sources = DaySources(week: week, calendar: calendar, reminders: reminders, board: board)
        dayBook.sources.thaws = { [weak thaw] in thaw?.list ?? ThawList() }
        _reminders = State(initialValue: reminders)
        let sound = PhoneSound()
        let spokenReminders = ReminderHandler(book: reminders, isPrivate: { sound.hasHeadphones })
        let guide = StepGuide(desk: desk, library: protocols, board: board)
        _guide = State(initialValue: guide)
        guide.reminders = spokenReminders
        let filling = FillHandler(plates: plates, mixes: mixes)
        filling.steps = guide
        guide.filling = filling
        flow?.guide = guide
        let cues = TimerCues(timers: { board.timers })
        _cues = State(initialValue: cues)
        let runCues = RunCues(desk: desk, board: board)
        let leaving = LeavingBook()
        _leaving = State(initialValue: leaving)
        let dayCues = DayCues(book: dayBook, leaving: leaving, log: log, board: board)
        let speaking = flow.map { SpeakingUp(sources: [cues, runCues, dayCues, week, calendar], flow: $0, sound: sound) }
        _speaking = State(initialValue: speaking)
        flow?.quiet = { speaking?.quiet() }
        let variety = Variety()
        flow?.chooseWay = { variety.pick($0) }
        let scene = TalkScene(
            guide: guide, board: board, helper: helper, reminders: reminders, week: week, meetings: { calendar.planMeetings })
        flow?.scene = { scene.lines(about: $0) }
        flow?.didAnswer = {
            let made = LoggedCalculation($0.record, reagent: $0.request.reagent?.canonical)
            log.add(.calculation(made))
            guide.keep(made)
        }
        if let lexicon {
            let materials = MaterialDesk(desk: desk, library: protocols, shelf: stocks, book: locations, lab: lab, lexicon: lexicon)
            _materials = State(initialValue: materials)
            let gettingOut = MaterialHandler(materials)
            gettingOut.onScreen = { [weak guide] in guide?.onScreen }
            let shelf = ShelfHandler(shelf: stocks, book: locations, profile: profile, lexicon: lexicon, kits: lab.kits)
            flow?.things = ThingDesk([
                helper, spokenReminders, shelf, LabHandler(lab: lab, shelf: stocks, lexicon: lexicon, book: locations), filling, gettingOut, guide,
            ])
        }
        Self.useSerifTitles()
    }

    var body: some View {
        Group {
            if PictureRun.isOn {
                Color.clear
            } else if let flow, let lexicon, let speaking {
                RootView(flow: flow, voices: voices, board: board, lexicon: lexicon, speaking: speaking, cues: cues)
                    // Any screen under this one can ask for the shelf and the log, without each screen in
                    // between having to pass them on.
                    .environment(stocks)
                    .environment(locations)
                    .environment(lab)
                    .environment(pipettes)
                    .environment(tubes)
                    .environment(mixes)
                    .environment(plates)
                    .environment(profile)
                    .environment(voices)
                    .environment(log)
                    .environment(topics)
                    .environment(week)
                    .environment(calendar)
                    .environment(protocols)
                    .environment(guide)
                    .environment(speaking)
                    .environment(flow)
                    .environment(desk)
                    .environment(inbox)
                    .environment(dayBook)
                    .environment(leaving)
                    .environment(thaw)
                    .keepsThawReminder(thaw)
                    .showsTimersOutside(live, board: board)
                    .environment(reminders)
                    .keepsReminders(reminders)
                    .environment(shelf)
                    .environment(materials)
                    .environment(board)
                    .environment(door)
                    // After a restore the app is in front already, and the alerts are still the old ones.
                    .task { board.refresh() }
            } else {
                ContentUnavailableView(Copy.text("app.noVocabulary"), systemImage: "exclamationmark.triangle")
            }
        }
    }

    /// Screenshots start from an empty app and leave nothing behind.
    private static var isForScreenshots: Bool {
        #if DEBUG
        PictureRun.isOn || UserDefaults.standard.bool(forKey: "shot.memory")
        #else
        false
        #endif
    }

    private static func makeFlow(voices: VoiceCatalog, lexicon: LabLexicon) -> VoiceFlow {
        VoiceFlow(
            parser: IntentParser(lexicon: lexicon, isInBook: BundledBook.has), listener: BestListener(), speaker: SpeechReader(voices: voices),
            // Until the field question arrives in stage 7, everyone gets the phase 0 toolkits.
            phrases: lexicon.recognizerPhrases(for: [.core, .molecular, .microbialCulture, .cellCulture]),
            interpreter: makeInterpreter(), talker: makeTalker())
    }

    private static func makeTalker() -> (any Talking)? {
        if #available(iOS 26.0, *) { OnDeviceTalker.ifAvailable() } else { nil }
    }

    private static func makeInterpreter() -> (any Interpreting)? {
        if #available(iOS 26.0, *) { OnDeviceInterpreter.ifAvailable() } else { nil }
    }

    /// SwiftUI has no setting for the font of a navigation title, so this goes through UIKit.
    private static func useSerifTitles() {
        func serif(_ style: UIFont.TextStyle) -> UIFont {
            let plain = UIFontDescriptor.preferredFontDescriptor(withTextStyle: style)
            let bold = plain.withDesign(.serif)?.withSymbolicTraits(.traitBold) ?? plain
            return UIFont(descriptor: bold, size: 0)
        }
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: serif(.largeTitle)]
        UINavigationBar.appearance().titleTextAttributes = [.font: serif(.headline)]
    }
}
