import SwiftUI

extension LabwareFriend {
    var labware: Labware.Kind {
        switch self {
        case .tube: .tube
        case .pipette: .pipette
        case .timer: .timer
        case .clipboard: .clipboard
        case .centrifuge: .centrifuge
        case .plate: .plate
        case .bottle: .bottle
        }
    }

    /// The nervous one looks it.
    var mood: Labware.Mood {
        switch self {
        case .pipette: .unsure
        case .plate: .asleep
        case .centrifuge: .happy
        default: .calm
        }
    }

    static let lines = 2
}

/// Erlen's shelf. Tap somebody and they say something. Nobody ever leaves.
struct FriendsPage: View {
    @State private var talking: LabwareFriend?
    @State private var taps = 0
    @Environment(SessionLog.self) private var log
    @Environment(ItemKeeper<Stock>.self) private var stocks

    private var friends: [LabwareFriend] { LabwareFriend.allCases.filter(Extras.shared.friends.contains) }

    var body: some View {
        SettingsScroll(title: "fun.friends") {
            SpeechBubble(words: words, others: friends.flatMap { friend in (1...LabwareFriend.lines).map { line(friend, $0) } })
                .frame(maxWidth: .infinity)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 14, alignment: .bottom)], spacing: 22) {
                ForEach(friends) { friend in
                    Button {
                        talking = friend
                        taps += 1
                        LittleSounds.pop.play()
                        AccessibilityNotification.Announcement(words).post()
                    } label: { FriendLabel(friend: friend, hops: talking == friend ? taps : 0) }
                }
            }
            .buttonStyle(PressStyle())
            if friends.count < LabwareFriend.allCases.count {
                Text(Copy.text("fun.friends.shy")).foregroundStyle(Look.faintInk)
            }
        }
        .onAppear {
            Extras.shared.meet(LabwareFriend.outNow(
                entries: log.everyEntry, hasEndedSession: !log.past.isEmpty, hasStock: !stocks.items.isEmpty))
        }
        .buzzes(.impact(weight: .light), trigger: taps)
    }

    private var words: String {
        talking.map { line($0, taps % LabwareFriend.lines + 1) } ?? Copy.text("fun.friends.body")
    }

    private func line(_ friend: LabwareFriend, _ number: Int) -> String { Copy.text("meet.friend.\(friend.rawValue).\(number)") }
}

private struct FriendLabel: View {
    let friend: LabwareFriend
    let hops: Int

    var body: some View {
        VStack(spacing: 6) {
            Labware(kind: friend.labware, mood: friend.mood).frame(height: 96).hops(on: hops)
            Look.agar.frame(height: 8).overlay { Rectangle().stroke(Look.ink, lineWidth: 2) }
            Text(Copy.text("fun.friend.\(friend.rawValue)")).font(.system(.subheadline, design: .rounded, weight: .semibold))
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}
