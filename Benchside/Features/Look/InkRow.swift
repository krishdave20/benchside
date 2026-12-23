import SwiftUI

/// Rows on one sheet of paper with a thin line between them, in place of a box around each.
struct InkSheet<Item: Identifiable, Row: View>: View {
    let items: [Item]
    /// The line between rows starts at their words. False if there is no icon in front of them.
    var hasIcon = true
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Rectangle().fill(Look.ink.opacity(0.14)).frame(height: 1.5).padding(.leading, hasIcon ? 74 : 20).padding(.trailing, 18) }
                row(item)
            }
        }
        .padding(.vertical, 6)
        .background(Look.card, in: SketchBox())
        .overlay { SketchBox().stroke(Look.ink, lineWidth: Look.line) }
    }
}

/// What a row that opens a page shows. Put it in a link or a button.
struct InkRow<Icon: View>: View {
    let title: String
    /// Room at the sides. Rows without a sheet around them need less.
    var inset: CGFloat = 20
    @ViewBuilder let icon: Icon
    @Environment(\.atBench) private var atBench

    var body: some View {
        HStack(spacing: 16) {
            icon.iconColumn(38).accessibilityHidden(true)
            Text(title)
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            Image(systemName: "chevron.forward")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Look.faintInk)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, inset)
        .padding(.vertical, 12)
        .frame(minHeight: atBench ? 80 : 70)
        .contentShape(Rectangle())
    }
}

extension View {
    /// An icon at the start of a row. It stops growing before it runs out of its column and into the
    /// words, which go on growing.
    func iconColumn(_ width: CGFloat) -> some View { dynamicTypeSize(...DynamicTypeSize.xxLarge).frame(width: width) }
}

extension InkRow where Icon == AnyView {
    init(title: String, symbol: String, inset: CGFloat = 20) {
        self.init(title: title, inset: inset) {
            AnyView(Image(systemName: symbol).font(.title2.weight(.semibold)).foregroundStyle(Look.accent))
        }
    }
}

/// A small icon right next to its words. Inside a list, a plain label puts it in a wide column.
struct TightLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            configuration.icon.imageScale(.small)
            configuration.title
        }
    }
}

extension LabelStyle where Self == TightLabelStyle {
    static var tight: TightLabelStyle { TightLabelStyle() }
}
