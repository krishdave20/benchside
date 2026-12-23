import Foundation
import Testing
import UIKit

@testable import Benchside

/// Saves a picture of every main screen, to look at them without a simulator. Off unless asked for:
///
///     TEST_RUNNER_ERLEN_PICTURES=1 xcodebuild test -project Benchside.xcodeproj -scheme Benchside \
///         -destination 'id=<phone>' -only-testing:BenchsideTests/ScreenPictures
///     xcrun devicectl device copy from --device <phone> --domain-type appDataContainer \
///         --domain-identifier dev.benchside.Benchside --source Documents/ErlenPictures --destination <folder>
///
/// The phone has to be unlocked. All the data is made up, and no saved file of the app is opened.
@Suite(.enabled(if: PictureRun.isOn, "Set TEST_RUNNER_ERLEN_PICTURES=1 to take pictures"), .serialized)
@MainActor struct ScreenPictures {
    /// Emptied once for the whole run.
    private static let emptied = Result { try ScreenCamera.emptyFolder() }

    @Test(arguments: PictureScreen.all, PictureLook.allCases)
    func picture(of screen: PictureScreen, look: PictureLook) async throws {
        // The app would have opened its real files if this were false.
        try #require(PictureRun.isOn)
        try Self.emptied.get()
        let stayedOn = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        UIView.setAnimationsEnabled(false)
        defer {
            UIApplication.shared.isIdleTimerDisabled = stayedOn
            UIView.setAnimationsEnabled(true)
            UserDefaults().removePersistentDomain(forName: PictureWorld.settingsName)
        }
        let camera = try await ScreenCamera()
        try await camera.take(screen.make(), name: screen.name, look: look, wait: screen.wait)
    }
}
