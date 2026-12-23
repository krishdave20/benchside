import SwiftUI

/// "Get to know Erlen": a short chat, one question at a time. The account is made by the last button
/// only. Every question can be left empty, and the button at the top skips the rest. A look, a voice
/// or how chatty he is are settings, so those stay.
struct Onboarding: View {
    /// In order.
    enum Step: Int, CaseIterable { case hello, field, work, experience, chatty, dress, voice, extras }

    @State private var step: Step
    /// Extras are brought up once, ever. This is decided when the chat opens, so the question does not
    /// vanish while somebody is reading it.
    @State private var steps = Step.allCases.filter { $0 != .extras || !Extras.shared.wasAsked }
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
            VStack(alignment: .leading, spacing: 28) { question }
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
        // Skipping the rest is a no to this too.
        .onDisappear { Extras.shared.markAsked() }
    }

    // MARK: Questions

    @ViewBuilder private var question: some View {
        switch step {
        case .hello:
            asks("hello", answer: draft.callName)
            Text(Copy.text("welcome.hello.body"))
            ProfileLine(title: Copy.text("welcome.name"), prompt: Copy.text("account.optional"), text: $draft.name)
                .textContentType(.name)
                .textInputAutocapitalization(.words)
            Text(Copy.text("account.privacy")).foregroundStyle(Look.faintInk)
        case .field:
            asks("field", answer: draft.fields.isEmpty ? nil : "")
            Text(Copy.text("welcome.field.body"))
            FieldPicker(fields: $draft.fields)
        case .work:
            asks("work", answer: draft.work.isEmpty ? nil : "")
            Text(Copy.text("account.work.detail"))
            WorkPicker(work: $draft.work)
        case .experience:
            asks("experience", answer: draft.experience.map { _ in "" })
            ExperiencePicker(experience: $draft.experience)
        case .chatty:
            asks("chatty")
            Text(Copy.text("welcome.chatty.body"))
            ChattyPicker()
        case .dress:
            // The same view as at the top of Settings, saving to the same place.
            VStack(alignment: .leading, spacing: 8) {
                Text(Copy.text("welcome.dress.title"))
                    .font(Look.title(.largeTitle))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($isOnTitle)
                Text(Copy.text("welcome.dress.body")).font(.title3)
            }
            MeetErlen()
            VStack(alignment: .leading, spacing: 8) {
                Text(Copy.text("look.name")).font(Look.title(.headline)).accessibilityHidden(true)
                FlaskNameField()
            }
        case .voice:
            asks("voice")
            Text(Copy.text("welcome.voice.body"))
            VoiceStep()
        case .extras:
            asks("extras")
            Text(Copy.text("welcome.extras.body"))
            ExtrasPicker()
        }
    }

    /// He asks, and has something to say to the answer. Nil means there is none yet.
    private func asks(_ name: String, answer: String? = nil) -> some View {
        ChatQuestion(name: name, answer: answer).accessibilityFocused($isOnTitle)
    }

    /// Nothing filled in, so the button says that going on skips it.
    private var isUnanswered: Bool {
        switch step {
        case .hello: draft.callName == nil
        case .field: draft.fields.isEmpty
        case .work: draft.work.isEmpty
        case .experience: draft.experience == nil
        case .chatty, .dress, .voice, .extras: false
        }
    }

    // MARK: Getting around

    private var place: Int { steps.firstIndex(of: step) ?? 0 }

    private var top: some View {
        HStack {
            Text(Copy.text("welcome.step", String(place + 1), String(steps.count)))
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
            if place > 0 {
                Button(Copy.text("welcome.back")) { go(to: steps[place - 1]) }.buttonStyle(InkButtonStyle())
            }
            Spacer()
            if place + 1 < steps.count {
                Button(Copy.text(isUnanswered ? "welcome.skipOne" : "welcome.next")) { go(to: steps[place + 1]) }
                    .buttonStyle(InkButtonStyle(isProminent: !isUnanswered))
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

/// Erlen with a question in his bubble. An answer gets a hop and another line.
struct ChatQuestion: View {
    /// The lines are `meet.chat.<name>` and `meet.chat.<name>.answer`.
    let name: String
    let answer: String?

    var body: some View {
        let ask = Copy.text("meet.chat.\(name)", FlaskName.current)
        let reply = answer.map { Copy.text("meet.chat.\(name).answer", $0) }
        VStack(spacing: 14) {
            SpeechBubble(words: reply ?? ask, others: [ask]).accessibilityAddTraits(.isHeader)
            Labware(kind: .flask, mood: reply == nil ? .calm : .happy)
                .frame(height: 130)
                .hops(on: reply == nil)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Opens "Get to know Erlen" once, at a launch when nothing is running.
    func offersAccount() -> some View { modifier(AccountOffer()) }

    /// Shows "Get to know Erlen" over everything.
    func getsToKnowErlen(isPresented: Binding<Bool>) -> some View { modifier(OnboardingCover(isPresented: isPresented)) }
}

/// Hands the chat every shared object that it and the views in it read. A cover normally gets them from
/// the screen under it, but on a first launch it can be built before they arrive, which is a crash.
/// Anything new that a question reads with `@Environment` has to be added here.
private struct OnboardingCover: ViewModifier {
    @Binding var isPresented: Bool
    @Environment(ProfileKeeper.self) private var keeper
    @Environment(VoiceCatalog.self) private var voices
    @Environment(\.littleMovements) private var littleMovements

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: $isPresented) {
            Onboarding(profile: keeper.profile)
                .environment(keeper)
                .environment(voices)
                .environment(\.littleMovements, littleMovements)
        }
    }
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
            .getsToKnowErlen(isPresented: $isOpen)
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
