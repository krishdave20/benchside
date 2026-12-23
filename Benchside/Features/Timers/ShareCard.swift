import SwiftUI
import UniformTypeIdentifiers

/// What a timer's card says: when it is done, for a labmate who is waiting for the gel box or the
/// centrifuge. There is a name on it only if the person puts one there.
struct ShareCard: Hashable, Sendable {
    var title: String
    var time: String
    /// Always on it, because a card may be read a day later.
    var day: String
    /// A machine that heats and cools takes a while that nobody can work out.
    var isEstimate: Bool
    var isSpin: Bool
    var line: String?
    var from: String?

    /// Nil if there is no time to give: the timer is paused, finished, or waiting for someone.
    init?(_ run: TimerRun, at date: Date, line: String = "", from: String = "", style: Date.FormatStyle = Date.FormatStyle()) {
        guard run.phase(at: date) == .running, let finish = run.estimatedFinish(at: date) else { return nil }
        title = TimerText().name(run.name)
        time = finish.formatted(style.hour().minute())
        day = finish.formatted(style.weekday(.wide).month(.wide).day())
        isEstimate = run.finishIsEstimate
        isSpin = ["spin", "centrifug", "pellet"].contains { run.name?.lowercased().contains($0) == true }
        self.line = line.nilIfBlank
        self.from = from.nilIfBlank
    }

    var lead: String { Copy.text(isEstimate ? "card.estimate" : "card.done") }

    /// The card in words, for VoiceOver.
    var spoken: String { [title, "\(lead) \(time)", day, line, from].compactMap(\.self).joined(separator: ", ") }
}

/// The card as it is drawn, on the screen and in the picture.
struct ShareCardFace: View {
    let card: ShareCard

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(card.title).font(Look.title(.title2))
                VStack(alignment: .leading, spacing: 0) {
                    Text(card.lead).font(.headline).foregroundStyle(Look.faintInk)
                    Text(card.time)
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .highlighted()
                    Text(card.day).font(.subheadline).foregroundStyle(Look.faintInk).padding(.top, 6)
                }
                if let line = card.line { Text(line).font(.title3).padding(.top, 4) }
                if let from = card.from { Text(from).font(.system(.headline, design: .serif).italic()) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Labware(kind: card.isSpin ? .centrifuge : .timer, mood: .happy, isStill: true).frame(width: 84, height: 100)
        }
        .sketchCard()
        .padding(18)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        // Paper on every phone, and the same size of text, because somebody else will look at it.
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.spoken)
    }
}

/// The picture is made when somebody picks where to send it, and is never kept in the app.
struct ShareCardPicture: Transferable, Sendable {
    let card: ShareCard

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in try await item.png() }
            .suggestedFileName { "\($0.card.title).png" }
    }

    @MainActor func png() throws -> Data {
        let renderer = ImageRenderer(content: ShareCardFace(card: card).frame(width: 360))
        renderer.scale = 3
        renderer.isOpaque = true
        guard let data = renderer.uiImage?.pngData() else { throw CocoaError(.fileWriteUnknown) }
        return data
    }
}
