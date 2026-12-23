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

extension View {
    /// The paper behind buttons at the foot of a page. What scrolls under it fades out first.
    func footOfPage() -> some View {
        background(Look.page)
            .background(alignment: .top) {
                LinearGradient(colors: [Look.page.opacity(0), Look.page], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24)
                    .offset(y: -24)
                    .allowsHitTesting(false)
            }
    }
}
