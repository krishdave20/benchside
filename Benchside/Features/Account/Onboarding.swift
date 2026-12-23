import SwiftUI

/// "Get to know Erlen": a few short screens. The account is made by the last button only, and Skip
/// on any screen closes this. A look or voice that was picked is a setting, so it stays.
struct Onboarding: View {
    /// In order.
    enum Step: Int, CaseIterable { case hello, dress, voice, field, tour }

    @State private var step: Step
    /// Starts with what is already saved, so a name typed in Settings is not asked for again.
    @State private var draft: Profile
    @AccessibilityFocusState private var isOnTitle: Bool
    @Environment(ProfileKeeper.self) private var keeper
    @Environment(\.dismiss) private var dismiss
    @Environment(\.staysStill) private var staysStill

    init(profile: Profile, step: Step = .hello) {
        _draft = State(initialValue: profile)
        _step = State(initialValue: step)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                switch step {
                case .hello: hello
                case .dress: dress
                case .voice: voice
                case .field: field
                case .tour: tour
                }
            }
            // His bench in `MeetErlen` runs past exactly this margin, to the edge of the screen.
            .padding(.horizontal, SettingsStyle.margin)
            .padding(.vertical, 24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        // A new screen starts at the top, not where the last one was scrolled to.
        .id(step)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .top) { top }
        .safeAreaInset(edge: .bottom) { bottom }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .onChange(of: step) { isOnTitle = true }
    }

    // MARK: Screens

    private var hello: some View {
        Group {
            Labware(kind: .flask, mood: .happy).frame(height: 150).lands().frame(maxWidth: .infinity).accessibilityHidden(true)
            heading("welcome.hello.title", "welcome.hello.body")
            ProfileLine(title: Copy.text("welcome.name"), prompt: Copy.text("account.optional"), text: $draft.name)
                .textContentType(.name)
                .textInputAutocapitalization(.words)
            Text(Copy.text("account.privacy")).foregroundStyle(Look.faintInk)
        }
    }

    /// The same view as at the top of Settings, saving to the same place.
    private var dress: some View {
        Group {
            heading("welcome.dress.title", "welcome.dress.body")
            MeetErlen()
        }
    }

    private var voice: some View {
        Group {
            heading("welcome.voice.title", "welcome.voice.body")
            VoiceStep()
        }
    }

    private var field: some View {
        Group {
            heading("welcome.field.title", "welcome.field.body")
            FieldPicker(fields: $draft.fields)
            AccountSection(title: Copy.text("account.experience")) { ExperiencePicker(experience: $draft.experience) }
        }
    }

    private var tour: some View {
        Group {
            heading("welcome.tour.title", "welcome.tour.body")
            InkSheet(items: Ability.all) { ability in
                HStack(alignment: .top, spacing: 16) {
                    Labware(kind: ability.kind, mood: .calm).frame(width: 40, height: 52).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.text("welcome.\(ability.id).title")).font(Look.title(.headline))
                        Text(Copy.text("welcome.\(ability.id).body"))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .accessibilityElement(children: .combine)
            }
            Text(Copy.text("account.privacy")).foregroundStyle(Look.faintInk)
        }
    }

    private struct Ability: Identifiable {
        let id: String
        let kind: Labware.Kind
        static let all = [
            Ability(id: "math", kind: .tube), Ability(id: "timers", kind: .timer), Ability(id: "protocols", kind: .clipboard),
            Ability(id: "stocks", kind: .bottle),
        ]
    }

    private func heading(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.text(title))
                .font(Look.title(.largeTitle))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isOnTitle)
            Text(Copy.text(body)).font(.title3)
        }
    }

    // MARK: Getting around

    private var top: some View {
        HStack {
            Text(Copy.text("welcome.step", String(step.rawValue + 1), String(Step.allCases.count)))
                .monospacedDigit()
                .foregroundStyle(Look.faintInk)
            Spacer()
            Button(Copy.text(keeper.profile.isAccount ? "account.close" : "welcome.skip")) {
                if !keeper.profile.isAccount { keeper.turnDownAccount(keeping: draft) }
                dismiss()
            }
            .frame(minWidth: 44, minHeight: 44)
            .foregroundStyle(Look.accent)
        }
        .font(.headline)
        .padding(.horizontal, 24)
        .background(Look.page)
    }

    private var bottom: some View {
        HStack {
            if let before = Step(rawValue: step.rawValue - 1) {
                Button(Copy.text("welcome.back")) { go(to: before) }.buttonStyle(InkButtonStyle())
            }
            Spacer()
            if let after = Step(rawValue: step.rawValue + 1) {
                Button(Copy.text("welcome.next")) { go(to: after) }.buttonStyle(InkButtonStyle(isProminent: true))
            } else {
                Button(Copy.text(keeper.profile.isAccount ? "account.save" : "account.create")) {
                    keeper.makeAccount(draft)
                    dismiss()
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Look.page)
    }

    private func go(to next: Step) { withAnimation(staysStill ? nil : .snappy) { step = next } }
}

extension View {
    /// Opens "Get to know Erlen" once, at a launch when nothing is running.
    func offersAccount() -> some View { modifier(AccountOffer()) }
}

private struct AccountOffer: ViewModifier {
    @State private var isOpen = false
    @State private var hasLooked = false
    @Environment(ProfileKeeper.self) private var keeper
    @Environment(TimerBoard.self) private var board
    @Environment(SessionLog.self) private var log
    @Environment(ProtocolDesk.self) private var desk

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: $isOpen) { Onboarding(profile: keeper.profile) }
            .onAppear {
                // Looked at once per launch. A timer that ends later must not bring this up.
                guard !hasLooked else { return }
                hasLooked = true
                #if DEBUG
                // Screenshots choose their own screen.
                guard !UserDefaults.standard.bool(forKey: "shot.memory") else { return }
                #endif
                isOpen = OnboardingRule.opens(
                    offersAccount: keeper.offersAccount, timers: board.timers.runs.count, isInSession: log.isInSession,
                    protocolsUnderWay: desk.underWay.count)
            }
    }
}
