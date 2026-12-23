import Lexicon
import SwiftUI

enum SettingsPage: String, Hashable {
    case locations, look, voice, about, features, news
}

/// A short first page: who this is, a few rows, and the small print.
struct SettingsView: View {
    let voices: VoiceCatalog
    let lexicon: LabLexicon
    let open: (AppTab) -> Void
    @State private var path = NavigationPath()
    @State private var taps = 0
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LocationBook.self) private var places

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section { header.onThePage() }
                // The person's name and initials join My lab here, once the saved profile exists.
                Section {
                    NavigationLink(value: BenchTool.stocks) {
                        row("tool.stocks", "waterbottle", value: String(shelf.items.count))
                    }
                    NavigationLink(value: SettingsPage.locations) {
                        row("place.title", "mappin.and.ellipse", value: String(places.list.all.count))
                    }
                } header: { SettingsHeader("settings.lab") }
                .listRowBackground(Look.card)
                Section {
                    NavigationLink(value: SettingsPage.look) { row("settings.look", "paintbrush") }
                    NavigationLink(value: SettingsPage.voice) {
                        row("settings.voice", "speaker.wave.2", value: voices.current?.name ?? "")
                    }
                    NavigationLink(value: SettingsPage.about) { row("settings.about", "flask") }
                } header: { SettingsHeader("settings.erlen") }
                .listRowBackground(Look.card)
                Section {
                    NavigationLink(value: SettingsPage.features) { row("settings.features", "list.bullet") }
                    NavigationLink(value: SettingsPage.news) { row("settings.news", "newspaper") }
                }
                .listRowBackground(Look.card)
                Section { SettingsFooter().onThePage() }
            }
            .settingsPage("tab.settings")
            .navigationDestination(for: SettingsPage.self) { page in
                switch page {
                case .locations: LocationsView()
                case .look: LookPage()
                case .voice: VoicePicker(voices: voices)
                case .about: AboutErlen()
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

    private var header: some View {
        VStack(spacing: 14) {
            ErlenOnBench(taps: $taps)
            VStack(spacing: 4) {
                Text(Copy.text("app.name")).font(Look.title(.largeTitle)).accessibilityAddTraits(.isHeader)
                Text(Copy.text("app.line")).foregroundStyle(Look.faintInk)
            }
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func row(_ title: String, _ symbol: String, value: String = "") -> some View {
        LabeledContent {
            Text(value).monospacedDigit().foregroundStyle(Look.faintInk)
        } label: {
            Label {
                Text(Copy.text(title))
            } icon: {
                Image(systemName: symbol).foregroundStyle(Look.accent)
            }
        }
    }
}

/// The small print: the website, privacy, the version, and one line that is only there for fun.
struct SettingsFooter: View {
    /// Chosen once for each visit, so it does not change while someone reads it.
    @State private var line = Int.random(in: 1...Self.lines)
    static let lines = 5

    var body: some View {
        VStack(spacing: 10) {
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
                // A row with a plain link would open it from anywhere in the row.
                .buttonStyle(.borderless)
                .accessibilityHint(Copy.text("settings.website.hint"))
            }
            Text(Copy.text("settings.privacy"))
            if Jokes.shared.isOn { Text(Copy.text("settings.foot.\(line)")).font(.system(.footnote, design: .serif).italic()) }
            Text(Copy.text("about.version", AppFacts.version)).monospacedDigit()
        }
        .font(.footnote)
        .foregroundStyle(Look.faintInk)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.bottom, 12)
    }
}
