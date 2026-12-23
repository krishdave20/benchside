import SwiftUI

/// The look of `InkSheet` for rows in a `List`. Only a real list can be swiped, so the rows that can
/// be deleted that way each draw their own slice of the sheet.
extension View {
    ///
    /// The line under a row starts at its words. Pass false if there is no icon in front of them.
    func onSheet(row index: Int = 0, of count: Int = 1, hasIcon: Bool = true) -> some View {
        modifier(SheetSlice(isFirst: index == 0, isLast: index == count - 1, hasIcon: hasIcon))
    }

    /// For a title or a drawing that sits on the page itself.
    func onPage(_ room: RoomAbove = .usual) -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: room.rawValue, leading: 24, bottom: 2, trailing: 24))
    }

    /// A list on the notebook page, ready for rows like these. Pass false where the paper is
    /// already there, because two sheets of it would not line up.
    func inkList(drawsPaper: Bool = true) -> some View {
        listStyle(.plain)
            .foregroundStyle(Look.ink)
            .scrollContentBackground(.hidden)
            .background { if drawsPaper { PageBackground() } }
    }
}

/// The space over a row that sits on the page. Together with the space over a sheet, this is all the
/// spacing there is in these lists.
enum RoomAbove: CGFloat {
    /// Right at the top of the page.
    case first = 8
    case usual = 14
    /// More than below it, so a title goes with what it is about.
    case title = 26
}

private struct SheetSlice: ViewModifier {
    let isFirst: Bool
    let isLast: Bool
    let hasIcon: Bool
    /// How far the sheet goes on past the row, out of sight.
    private let beyond: CGFloat = -40
    /// From this sheet up to whatever is above it.
    private let gap: CGFloat = 12

    func body(content: Content) -> some View {
        content
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: isFirst ? gap + 14 : 12, leading: 38, bottom: isLast ? 16 : 12, trailing: 32))
            .listRowBackground(sheet)
    }

    private var sheet: some View {
        let shape = SketchBox(hasStraightSides: !(isFirst && isLast))
        return shape
            .fill(Look.card)
            .overlay { shape.stroke(Look.ink, lineWidth: Look.line) }
            .padding(.top, isFirst ? gap : beyond)
            .padding(.bottom, isLast ? 2 : beyond)
            .padding(.horizontal, 20)
            .clipped()
            .overlay(alignment: .bottom) {
                if !isLast { Look.ink.opacity(0.14).frame(height: 1.5).padding(.leading, hasIcon ? 74 : 38).padding(.trailing, 38) }
            }
    }
}
