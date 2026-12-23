import Lexicon
import SwiftUI

enum SettingsPage: String, Identifiable {
    case me, backup, locations, units, steps, calendars, look, voice, tell, about, fun, features, news

    var id: Self { self }

    /// Three of them have their name from their own page.
    func title(for profile: Profile) -> String {
        switch self {
        case .me: AccountText().row(profile)
        case .locations: Copy.text("place.title")
        case .fun: Copy.text("extras.fun")
        default: Copy.text("settings.\(rawValue)")
        }
    }

    var symbol: String {
        switch self {
        case .me: "person"
        case .backup: "externaldrive"
        case .locations: "mappin.and.ellipse"
        case .units: "ruler"
        case .steps: "list.clipboard"
        case .calendars: "calendar"
        case .look: "paintbrush"
        case .voice: "speaker.wave.2"
        case .tell: "bubble.left.and.text.bubble.right"
        case .about: "flask"
        case .fun: "party.popper"
        case .features: "list.bullet"
        case .news: "newspaper"
        }
    }
}

/// Erlen himself, a few rows, and the small print.
struct SettingsView: View {
    let voices: VoiceCatalog
    let lexicon: LabLexicon
    let open: (AppTab) -> Void
    @State private var path = NavigationPath()
    @AppStorage(FlaskName.key) private var flaskName = ""
    @Environment(ProfileKeeper.self) private var keeper

    var body: some View {
        NavigationStack(path: $path) {
            SettingsScroll(title: "tab.settings") {
                MeetErlen()
                SettingsSection(title: "settings.you") { rows([.me, .backup]) }
                SettingsSection(title: "settings.lab") {
                    RuledRows(items: LabRow.all) { row in
                        switch row {
                        case .page(let page): link(page)
                        case .pipettes:
                            NavigationLink(value: HomePage.pipettes) {
                                InkRow(title: Copy.text("pipette.title"), symbol: "eyedropper", inset: 4)
                            }
                        case .tool(let tool):
                            NavigationLink(value: tool) {
                                InkRow(title: Copy.text("tool.\(tool.rawValue)"), inset: 4) {
                                    Labware(kind: tool.labware, isStill: true).frame(height: 46)
                                }
                            }
                        }
                    }
                }
                SettingsSection(words: FlaskName.shown(flaskName)) { rows(erlenRows) }
                SettingsFooter()
            }
            .buttonStyle(PressStyle())
            .navigationDestination(for: SettingsPage.self) { page in
                switch page {
                case .me: AccountPage()
                case .backup: BackupPage()
                case .locations: LocationsView()
                case .units: UnitsPage()
                case .steps: StepsPage()
                case .calendars: CalendarsPage()
                case .look: LookPage()
                case .voice: VoicePicker(voices: voices)
                case .tell: TellPage()
                case .about: AboutErlen()
                case .fun: FunPage()
                case .features: FeaturesPage(open: open)
                case .news: NewsPage()
                }
            }
            // My stocks and the calculators open here too, as the same pages.
            .homePages(lexicon: lexicon)
        }
        #if DEBUG
        // `-shot.tab 4 -shot.page look` opens one page, for screenshots.
        .task {
            UserDefaults.standard.string(forKey: "shot.page").flatMap(SettingsPage.init(rawValue:)).map { path.append($0) }
        }
        #endif
    }

    /// No row for the fun unless some of it is on.
    private var erlenRows: [SettingsPage] {
        [.about, .look, .voice, .tell] + (Extras.shared.shown(in: .fun).isEmpty ? [] : [.fun]) + [.features, .news]
    }

    private func rows(_ pages: [SettingsPage]) -> some View { RuledRows(items: pages) { link($0) } }

    private func link(_ page: SettingsPage) -> some View {
        NavigationLink(value: page) { InkRow(title: page.title(for: keeper.profile), symbol: page.symbol, inset: 4) }
    }
}

/// My lab opens both kinds of page from one sheet.
private enum LabRow: Identifiable {
    case page(SettingsPage), tool(BenchTool), pipettes

    static let all = [LabRow.tool(.stocks), .page(.locations), .pipettes, .page(.units), .page(.steps), .page(.calendars), .tool(.reference)]

    var id: String {
        switch self {
        case .page(let page): page.rawValue
        case .tool(let tool): tool.id
        case .pipettes: "pipettes"
        }
    }
}

/// The small print: the website, privacy, the version, and one line that is only there for fun.
struct SettingsFooter: View {
    /// Chosen once for each visit, so it does not change while someone reads it.
    @State private var line = Int.random(in: 1...Self.lines)
    static let lines = 6

    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 4) {
                Text(Copy.text("app.name")).font(Look.title(.largeTitle)).accessibilityAddTraits(.isHeader)
                DrawnLine().frame(width: 120)
                Text(Copy.text("app.line")).font(.body)
            }
            .foregroundStyle(Look.ink)
            if let website = AppFacts.website {
                Link(destination: website) {
                    HStack(spacing: 6) {
                        Text(Copy.text("settings.website"))
                        Image(systemName: "arrow.up.right").imageScale(.small).accessibilityHidden(true)
                    }
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(Look.accent)
                    .padding(.horizontal, 20)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityHint(Copy.text("settings.website.hint"))
            }
            Text(Copy.text("settings.privacy"))
            if Jokes.shared.isOn { Text(Copy.text("settings.foot.\(line)")).font(.system(.footnote, design: .serif).italic()) }
            Text(Copy.text("release.footer", AppFacts.version ?? "", Copy.text("release.\(Release.current.stage.rawValue)"), AppFacts.build ?? ""))
                .monospacedDigit()
        }
        .font(.footnote)
        .foregroundStyle(Look.faintInk)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.bottom, 12)
    }
}
