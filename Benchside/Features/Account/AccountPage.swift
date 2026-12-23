import SwiftUI

/// The account on this phone: change it, or delete it. Without one, a way to make it.
struct AccountPage: View {
    @State private var isGettingToKnow = false
    @Environment(ProfileKeeper.self) private var keeper

    var body: some View {
        // `@Bindable` makes `$keeper` available, because an environment value has no bindings itself.
        @Bindable var keeper = keeper
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                if !keeper.profile.isAccount {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(Copy.text("account.none"))
                        Button(Copy.text("account.create")) { isGettingToKnow = true }
                            .buttonStyle(InkButtonStyle(isProminent: true))
                    }
                    .sketchCard()
                }
                VStack(alignment: .leading, spacing: 22) {
                    ProfileLine(title: Copy.text("account.name"), prompt: Copy.text("account.optional"), text: $keeper.profile.name)
                        .textContentType(.name)
                        .textInputAutocapitalization(.words)
                    // Empty shows the ones worked out from the name, which are used until others are typed.
                    ProfileLine(
                        title: Copy.text("account.initials"), prompt: keeper.profile.initials ?? Copy.text("account.optional"),
                        text: $keeper.profile.typedInitials
                    )
                    .textInputAutocapitalization(.characters)
                }
                .sketchCard()
                AccountSection(title: Copy.text("account.fields"), detail: Copy.text("account.fields.detail")) {
                    FieldPicker(fields: $keeper.profile.fields)
                }
                AccountSection(title: Copy.text("account.work"), detail: Copy.text("account.work.detail")) {
                    WorkPicker(work: $keeper.profile.work)
                }
                AccountSection(title: Copy.text("account.experience")) {
                    ExperiencePicker(experience: $keeper.profile.experience)
                }
                Text(Copy.text("account.privacy")).foregroundStyle(Look.faintInk)
                if keeper.profile.isAccount {
                    Button(Copy.text("welcome.open")) { isGettingToKnow = true }.buttonStyle(InkButtonStyle())
                    NavigationLink(Copy.text("account.delete")) { DeleteAccountPage() }.buttonStyle(InkButtonStyle())
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(AccountText().row(keeper.profile))
        .navigationBarTitleDisplayMode(.inline)
        .getsToKnowErlen(isPresented: $isGettingToKnow)
    }
}

/// Says what goes and what stays, and asks once more before anything does.
struct DeleteAccountPage: View {
    @State private var extras: Set<AccountEraser.Extra> = []
    @State private var isAsking = false
    @State private var hasFailed = false
    @Environment(\.dismiss) private var dismiss
    @Environment(ProfileKeeper.self) private var keeper
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LocationBook.self) private var places
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics
    @Environment(LabThings.self) private var lab
    @Environment(MyWeek.self) private var week
    @Environment(ItemKeeper<SavedProtocol>.self) private var protocols
    @Environment(CalendarBook.self) private var calendar
    @Environment(LabDoor.self) private var door
    @Environment(ProtocolDesk.self) private var desk
    @Environment(DayBook.self) private var day
    @Environment(LeavingBook.self) private var leaving
    @Environment(ThawBook.self) private var thaw
    @Environment(ReminderBook.self) private var reminders
    @Environment(ItemKeeper<Pipette>.self) private var pipettes
    @Environment(ItemKeeper<Tube>.self) private var tubes
    @Environment(ItemKeeper<MixSheet>.self) private var mixes
    @Environment(ItemKeeper<PlateSheet>.self) private var plates
    @Environment(VoiceFlow.self) private var flow: VoiceFlow?

    private var eraser: AccountEraser {
        AccountEraser(
            keeper: keeper, shelf: shelf, places: places, log: log, protocols: protocols, week: week,
            calendar: calendar, topics: topics, lab: lab, desk: desk, day: day, leaving: leaving, thaw: thaw, reminders: reminders,
            sheets: .init(pipettes: pipettes, tubes: tubes, mixes: mixes, plates: plates), fun: .shared,
            ear: flow.map { SessionEar(flow: $0) })
    }
    private let text = AccountText()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(Copy.text("account.delete.clears"))
                    Text(Copy.text("account.delete.keeps"))
                    if !door.restorer.copies.isEmpty { Text(Copy.text("backup.copies.account")) }
                }
                .sketchCard()
                AccountSection(title: Copy.text("account.delete.more"), detail: Copy.text("account.delete.more.detail")) {
                    InkSheet(items: AccountEraser.Extra.allCases, hasIcon: false) { extra in
                        PickRow(title: text.extra(extra, count: eraser.count(extra)), isPicked: extras.contains(extra)) {
                            if extras.remove(extra) == nil { extras.insert(extra) }
                        }
                    }
                }
                Button(Copy.text("account.delete"), role: .destructive) { isAsking = true }
                    .buttonStyle(InkButtonStyle(isProminent: true))
            }
            .padding(20)
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("account.delete"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(Copy.text("account.delete.question"), isPresented: $isAsking) {
            Button(Copy.text("account.delete.yes"), role: .destructive) {
                if eraser.delete(alongWith: extras) { dismiss() } else { hasFailed = true }
            }
            Button(Copy.text("account.delete.no"), role: .cancel) {}
        } message: {
            Text(text.deleteQuestion(AccountEraser.Extra.allCases.filter(extras.contains), count: eraser.count))
        }
        .alert(Copy.text("account.delete.failed"), isPresented: $hasFailed) {
            Button(Copy.text("account.close")) { dismiss() }
        }
    }
}
