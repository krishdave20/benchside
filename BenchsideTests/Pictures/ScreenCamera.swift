import SwiftUI
import UIKit

/// The ways each screen is looked at.
enum PictureLook: String, CaseIterable {
    case light, dark, large, small

    /// Text styles have one size on a Mac, so large text can only be looked at on an iPhone or in a simulator.
    static var here: [PictureLook] {
        #if targetEnvironment(macCatalyst)
        allCases.filter { $0 != .large }
        #else
        allCases
        #endif
    }

    var style: UIUserInterfaceStyle { self == .dark ? .dark : .light }
    /// Two steps into the accessibility sizes, or the usual one whatever the phone is set to.
    var textSize: UIContentSizeCategory { self == .large ? .accessibilityExtraLarge : .large }
    /// The smallest iPhone width there is, or the size of a usual one. Nil for the whole screen.
    var size: CGSize? {
        if self == .small { return CGSize(width: 320, height: 568) }
        #if targetEnvironment(macCatalyst)
        // A window on a Mac is about three times as wide as a phone.
        return CGSize(width: 393, height: 852)
        #else
        return nil
        #endif
    }
    /// What the status bar and the home line take on a phone of that size.
    var edges: UIEdgeInsets {
        self == .small ? UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0) : UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)
    }
    /// Long pages are scrolled for this many pictures at most.
    var pages: Int {
        switch self {
        case .light: 3
        case .dark: 1
        case .large: 4
        case .small: 2
        }
    }
}

/// Shows a view in a window of its own and saves what that window draws. It never takes a picture of
/// the phone's screen, so nothing else that is on it can end up in one.
@MainActor final class ScreenCamera {
    enum Problem: Error { case noScene, noImage, blank }

    /// In the app's Documents, so it can be copied off the phone.
    static let folder = URL.documentsDirectory.appending(path: "ErlenPictures", directoryHint: .isDirectory)

    private let scene: UIWindowScene

    /// Waits for the app to be in front. A locked phone never gets there.
    init() async throws {
        for _ in 0..<100 {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            if let scene = scenes.first(where: { $0.activationState == .foregroundActive }) {
                self.scene = scene
                return
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw Problem.noScene
    }

    /// Only ever empties its own folder.
    static func emptyFolder() throws {
        let files = FileManager.default
        if files.fileExists(atPath: folder.path) { try files.removeItem(at: folder) }
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    func take(_ view: AnyView, name: String, look: PictureLook, wait: Duration) async throws {
        let window = UIWindow(windowScene: scene)
        if let size = look.size { window.frame = CGRect(origin: .zero, size: size) }
        window.windowLevel = .normal + 1
        window.overrideUserInterfaceStyle = look.style
        window.traitOverrides.preferredContentSizeCategory = look.textSize
        #if targetEnvironment(macCatalyst)
        window.tintAdjustmentMode = .normal
        // The idiom stays the Mac's. A stepper crashes there if it is told that it is on a phone.
        window.traitOverrides.horizontalSizeClass = .compact
        window.traitOverrides.verticalSizeClass = .regular
        #endif
        let page = UIHostingController(rootView: view)
        window.rootViewController = page
        window.isHidden = false
        #if targetEnvironment(macCatalyst)
        let (wanted, there) = (look.edges, window.safeAreaInsets)
        page.additionalSafeAreaInsets = UIEdgeInsets(
            top: max(0, wanted.top - there.top), left: 0, bottom: max(0, wanted.bottom - there.bottom), right: 0)
        #endif
        defer {
            // Takes the view down before the window, so its onDisappear runs now and not in a later picture.
            window.rootViewController = nil
            window.isHidden = true
            window.windowScene = nil
        }
        try await Task.sleep(for: wait)
        window.layoutIfNeeded()

        for page in 1...look.pages {
            try save(window, as: "\(name)_\(look.rawValue)_\(page)")
            guard page < look.pages, scrollOn(in: window) else { return }
            try await Task.sleep(for: .milliseconds(250))
        }
    }

    private func save(_ window: UIWindow, as name: String) throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = true
        var isDrawn = false
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            isDrawn = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        guard isDrawn, let data = image.pngData() else { throw Problem.noImage }
        try data.write(to: Self.folder.appending(path: "\(name).png"))
        if Self.isBlank(image) { throw Problem.blank }
    }

    /// One flat colour from edge to edge.
    private static func isBlank(_ image: UIImage) -> Bool {
        let (width, height) = (60, 120)
        var pixels = [UInt32](repeating: 0, count: width * height)
        let isRead = pixels.withUnsafeMutableBytes { bytes in
            guard let cgImage = image.cgImage,
                let context = CGContext(
                    data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return !isRead || Set(pixels).count < 2
    }

    /// Moves the main list or page on by almost one height. False if it is at its end.
    private func scrollOn(in window: UIWindow) -> Bool {
        guard let scroll = Self.scrollViews(in: window).max(by: { $0.bounds.area < $1.bounds.area }) else { return false }
        let insets = scroll.adjustedContentInset
        let seen = scroll.bounds.height - insets.top - insets.bottom
        let end = scroll.contentSize.height + insets.bottom - scroll.bounds.height
        guard seen > 80, end - scroll.contentOffset.y > 4 else { return false }
        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: min(end, scroll.contentOffset.y + seen - 40)), animated: false)
        return true
    }

    private static func scrollViews(in view: UIView) -> [UIScrollView] {
        let inside = view.subviews.flatMap(scrollViews)
        guard let scroll = view as? UIScrollView, !(view is UITextView), !scroll.isHidden, scroll.isScrollEnabled else { return inside }
        return [scroll] + inside
    }
}

private extension CGRect {
    var area: CGFloat { width * height }
}
