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
    /// From this sheet up to whatever is above it.
    private let gap: CGFloat = 12

    func body(content: Content) -> some View {
        content
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: isFirst ? gap + 14 : 12, leading: 38, bottom: isLast ? 16 : 12, trailing: 32))
            .listRowBackground(sheet)
    }

    private var sheet: some View {
        SketchSlice(isFirst: isFirst, isLast: isLast, isClosed: true)
            .fill(Look.card)
            .overlay { SketchSlice(isFirst: isFirst, isLast: isLast).stroke(Look.ink, lineWidth: Look.line) }
            .padding(.top, isFirst ? gap : 0)
            .padding(.bottom, isLast ? 2 : 0)
            .padding(.horizontal, 20)
            .overlay(alignment: .bottom) {
                if !isLast { Look.ink.opacity(0.14).frame(height: 1.5).padding(.leading, hasIcon ? 74 : 38).padding(.trailing, 38) }
            }
    }
}

/// One row's part of a `SketchBox`. The sides bow inside each row and are back in the same place at
/// its ends, so the outline goes on unbroken from one row to the next.
private struct SketchSlice: Shape {
    let isFirst: Bool
    let isLast: Bool
    /// For the paper itself. The outline has no line where two rows meet.
    var isClosed = false

    func path(in rect: CGRect) -> Path {
        let c = min(20, rect.width / 2, rect.height / 2)
        let bow = min(1.5, rect.height / 40)
        let (l, r, t, b) = (rect.minX, rect.maxX, rect.minY, rect.maxY)
        // Up the left side, over the top and down the right.
        let (top, bottom) = (isFirst ? t + c : t, isLast ? b - c : b)
        var path = Path()
        path.move(to: CGPoint(x: l, y: bottom))
        path.addQuadCurve(to: CGPoint(x: l, y: top), control: CGPoint(x: l - bow, y: rect.midY))
        if isFirst {
            path.addQuadCurve(to: CGPoint(x: l + c, y: t + bow), control: CGPoint(x: l, y: t + bow))
            path.addQuadCurve(to: CGPoint(x: r - c * 0.8, y: t), control: CGPoint(x: rect.midX, y: t - bow))
            path.addQuadCurve(to: CGPoint(x: r, y: top), control: CGPoint(x: r, y: t))
        } else if isClosed {
            path.addLine(to: CGPoint(x: r, y: top))
        } else {
            path.move(to: CGPoint(x: r, y: top))
        }
        path.addQuadCurve(to: CGPoint(x: r, y: bottom), control: CGPoint(x: r + bow, y: rect.midY))
        if isLast {
            path.addQuadCurve(to: CGPoint(x: r - c, y: b), control: CGPoint(x: r, y: b))
            path.addQuadCurve(to: CGPoint(x: l + c * 0.8, y: b - bow), control: CGPoint(x: rect.midX, y: b + bow))
            path.addQuadCurve(to: CGPoint(x: l, y: bottom), control: CGPoint(x: l, y: b - bow))
        }
        if isClosed { path.closeSubpath() }
        return path
    }
}
