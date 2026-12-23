import SwiftUI

/// How much Erlen jokes. It is made of the two switches in `Jokes`, so nothing new is saved.
enum Chattiness: String, CaseIterable, Identifiable {
    case quiet, friendly, full

    var id: Self { self }

    @MainActor static var current: Chattiness {
        get { Jokes.shared.isOn ? (Jokes.shared.isLoud ? .full : .friendly) : .quiet }
        set {
            Jokes.shared.isOn = newValue != .quiet
            if newValue != .quiet { Jokes.shared.isLoud = newValue == .full }
        }
    }

    /// The same line said three ways, whatever is chosen now. That is why it does not ask `Copy.text`.
    var sample: String {
        let line = Copy.lookup(Self.sampleLine) ?? ""
        return switch self {
        case .quiet: Copy.plain(Self.sampleLine) ?? line
        case .friendly: Calm.down(line)
        case .full: line
        }
    }

    static let sampleLine = "meet.chat.sample"
}

/// Three choices, each with a line to show what it does.
struct ChattyPicker: View {
    var body: some View {
        let current = Chattiness.current
        InkSheet(items: Chattiness.allCases, hasIcon: false) { choice in
            ChoiceRow(isChosen: choice == current) { Chattiness.current = choice } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.text("chatty.\(choice.rawValue)")).fontWeight(.semibold)
                    Text(choice.sample).font(.system(.subheadline, design: .serif)).foregroundStyle(Look.faintInk)
                }
            }
        }
        .buzzes(.selection, trigger: current)
    }
}
