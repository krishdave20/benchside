import SwiftUI

/// Puts things side by side in rows, centered unless told otherwise, and starts a new row when one is full. Large text
/// then wraps the buttons, and none of them has to shrink.
struct Wrap: Layout {
    var spacing: CGFloat = 10
    var lineSpacing: CGFloat = 12
    var isCentered = true

    private struct Row {
        var items: [(index: Int, size: CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(within: proposal.width ?? .infinity, subviews)
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(within: bounds.width, subviews) {
            var x = isCentered ? bounds.midX - row.width / 2 : bounds.minX
            for (index, size) in row.items {
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private func rows(within width: CGFloat, _ subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            // Never wider than the page: a very long word wraps inside its own button.
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            // Half a point of slack, because sizes come back rounded.
            if let last = rows.last, !last.items.isEmpty, last.width + spacing + size.width > width + 0.5 { rows.append(Row()) }
            let end = rows.count - 1
            rows[end].width += size.width + (rows[end].items.isEmpty ? 0 : spacing)
            rows[end].height = max(rows[end].height, size.height)
            rows[end].items.append((index, size))
        }
        return rows
    }
}
