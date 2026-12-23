import SwiftUI

/// Once a run is over: is any bottle it used running low? Tapping one puts it on the list, and
/// tapping again takes it off. It is not there without bottles, or with suggestions turned off.
struct LowAfterRun: View {
    let item: FollowedRun
    @Environment(LabThings.self) private var lab
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @AppStorage(Habits.offKey) private var isOff = false
    @State private var isPutAway = false

    var body: some View {
        let names = Self.names(item)
        if !isOff, !isPutAway, !names.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Copy.text("getout.after")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Button(Copy.text("getout.after.no")) { isPutAway = true }
                        .foregroundStyle(Look.accent).frame(minWidth: 44, minHeight: 44)
                }
                Wrap(isCentered: false) { ForEach(names, id: \.self, content: chip) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .sketchCard()
        }
    }

    /// Each bottle once, by the name on its label.
    static func names(_ item: FollowedRun) -> [String] {
        (item.bottles ?? []).map(\.name).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    /// Nil if it has been deleted since.
    private func bottle(_ name: String) -> Stock? {
        (item.bottles ?? []).first { $0.name == name }.flatMap { shelf[$0.bottle] }
    }

    private func chip(_ name: String) -> some View {
        let low = lab.lowList.item(name)
        return Button { if let low { lab.low.remove(low.id) } else { lab.runningLow(name, from: bottle(name)) } } label: {
            Label(name, systemImage: low == nil ? "circle" : "checkmark.circle.fill")
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityHint(Copy.text(low == nil ? "getout.low.add" : "getout.low.remove"))
        .accessibilityAddTraits(low == nil ? [] : .isSelected)
        .buzzes(.selection, trigger: low == nil)
    }
}
