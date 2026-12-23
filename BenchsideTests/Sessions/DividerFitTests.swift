import SwiftUI
import Testing

@testable import Benchside

@MainActor struct DividerFitTests {
    /// At the usual text size nobody has to scroll to reach the last divider. The chosen one is bold,
    /// so it is the widest.
    @Test(arguments: NotebookDivider.allCases) func allDividersFitASmallerPhone(chosen: NotebookDivider) {
        let row = UIHostingController(rootView: DividerRow(chosen: .constant(chosen)).fixedSize())
        let size = row.sizeThatFits(in: CGSize(width: 2000, height: 200))
        #expect(size.width <= 375, "\(chosen) needs \(size.width)")
    }
}
