import SwiftUI

/// One spot in a box, seen from above: a colored cap with a short name, or an empty ring. The
/// name is always there, so the color is only decoration.
struct SpotCap: View {
    let spot: String
    /// What is in it. Nil for an empty one.
    let name: String?
    let size: CGFloat
    /// The one somebody is looking for, or has picked.
    var isMarked = false
    var isTarget = false
    @Environment(\.staysStill) private var staysStill

    private static let colors = [
        Look.liquid, Look.agar, Look.blush, Look.pair(0xB9DE9C, 0x4F7F4A), Look.pair(0xCDB9EE, 0x6F5C9A),
        Look.pair(0xF7C6DC, 0x94607A),
    ]

    var body: some View {
        if isMarked, !staysStill {
            cap.phaseAnimator([1.0, 1.14]) { cap, scale in cap.scaleEffect(scale) } animation: { _ in .easeInOut(duration: 0.6) }
        } else {
            cap
        }
    }

    private var cap: some View {
        ZStack {
            WobblyCircle().fill(fill)
            WobblyCircle().stroke(isMarked || isTarget ? Look.accent : Look.ink.opacity(name == nil ? 0.45 : 1), lineWidth: line)
            if let name {
                Group {
                    if size < 44 {
                        Text(CapName.tiny(name)).font(.system(size: max(size * 0.38, 9), weight: .bold, design: .rounded))
                    } else {
                        VStack(spacing: -1) {
                            ForEach(Array(CapName.lines(name).enumerated()), id: \.offset) { Text($1) }
                        }
                        .font(.system(size: size * 0.23, weight: .bold, design: .rounded))
                        .padding(.horizontal, size * 0.1)
                    }
                }
                .foregroundStyle(Look.ink)
            } else if size >= 44 {
                Text(spot).font(.system(size: size * 0.24, weight: .semibold, design: .rounded)).foregroundStyle(Look.faintInk)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .contentShape(Rectangle())
    }

    private var fill: Color {
        if let name { return Self.colors[CapName.color(name, of: Self.colors.count)] }
        return isMarked || isTarget ? Look.highlighter : Look.card
    }

    private var line: CGFloat { (isMarked || isTarget ? 4 : name == nil ? 1.5 : 2.5) * (size < 44 ? 0.7 : 1) }
}
