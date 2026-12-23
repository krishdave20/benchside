import SwiftUI

extension View {
    /// The hand-drawn box around something that can be typed in.
    func inkField(isFocused: Bool = false) -> some View {
        frame(minHeight: 52)
            .padding(.horizontal, 14)
            .background { SketchBox(corner: 14).fill(isFocused ? Look.highlighter.opacity(0.35) : .clear) }
            .overlay { SketchBox(corner: 14).stroke(Look.ink, lineWidth: isFocused ? Look.line : 1.5) }
    }
}

/// What a menu shows when it is closed.
struct MenuLabel: View {
    let text: String
    var fills = false

    var body: some View {
        HStack(spacing: 6) {
            Text(text).font(Look.number(.headline)).lineLimit(fills ? 2 : 1)
            if fills { Spacer(minLength: 0) }
            Image(systemName: "chevron.up.chevron.down").font(.caption.bold()).foregroundStyle(Look.accent)
        }
        .padding(.horizontal, 12)
        .frame(minWidth: 92, maxWidth: fills ? .infinity : nil, minHeight: 52)
        .foregroundStyle(Look.ink)
        .overlay { SketchBox(corner: 14).stroke(Look.ink, lineWidth: 1.5) }
        .contentShape(Rectangle())
    }
}
