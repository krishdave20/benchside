import SwiftUI

/// A mask for a page that scrolls behind buttons. It fades out at the foot, so nothing ends in a hard
/// line, and goes on up behind the clock.
struct FadingFoot: View {
    let height: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: height)
        }
        .ignoresSafeArea(edges: .top)
    }
}
