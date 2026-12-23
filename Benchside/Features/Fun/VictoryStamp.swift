import SwiftUI

/// "IT WORKED" for a session. It has a row of its own, so it never covers a number, and it is not part
/// of the record. A tap puts it on or takes it off. With the extra off, there is nothing here at all.
///
/// Put `VictoryStamp(session: session)` anywhere a session is shown.
struct VictoryStamp: View {
    let session: Session.ID
    private var extras: Extras { .shared }

    var body: some View {
        if extras.isOn(.stamp) {
            let isOn = extras.stamped.contains(session)
            Button {
                extras.toggleStamp(session)
                if !isOn { LittleSounds.ding.play() }
            } label: {
                Group {
                    if isOn {
                        Text(Copy.text("fun.stamp.words"))
                            .textCase(.uppercase)
                            .font(.system(.title2, design: .rounded, weight: .black))
                            .foregroundStyle(Look.accent)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .overlay { SketchBox(corner: 10).stroke(Look.accent, lineWidth: 4) }
                            .rotationEffect(.degrees(-5))
                            .padding(.vertical, 8)
                            .moves(.squash, on: isOn)
                    } else {
                        Label(Copy.text("fun.stamp.add"), systemImage: "checkmark.seal").foregroundStyle(Look.accent)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOn ? .isSelected : [])
            .accessibilityHint(isOn ? Copy.text("fun.stamp.remove") : "")
            .buzzes(.success, trigger: isOn) { _, isOn in isOn }
        }
    }
}

/// The last sessions, each with a place for a stamp.
struct StampPage: View {
    @Environment(SessionLog.self) private var log
    private let text = SessionText()

    var body: some View {
        let recent = log.past.prefix(12)
        SettingsScroll(title: "fun.stamp") {
            Text(Copy.text(recent.isEmpty ? "fun.stamp.none" : "fun.stamp.body"))
            ForEach(recent) { session in
                VStack(alignment: .leading, spacing: 6) {
                    Text(session.title ?? text.moment(session.startedAt)).font(Look.title(.headline))
                    if session.title != nil { Text(text.moment(session.startedAt)).font(.subheadline).foregroundStyle(Look.faintInk) }
                    VictoryStamp(session: session.id)
                }
                .sketchCard()
            }
        }
    }
}
