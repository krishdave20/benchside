import Foundation
import Testing
import UIKit

@testable import Benchside

@MainActor @Suite struct ShareCardTests {
    /// 14:00 in London on a winter day, so no phone's own time or language matters.
    private let start = Date(timeIntervalSinceReferenceDate: 819_727_200)
    private let style = Date.FormatStyle(locale: Locale(identifier: "en_GB"), timeZone: TimeZone(identifier: "Europe/London") ?? .gmt)

    private func card(_ run: TimerRun, after minutes: Double = 0, line: String = "", from: String = "") -> ShareCard? {
        ShareCard(run, at: start.addingTimeInterval(minutes * 60), line: line, from: from, style: style)
    }

    private func run(_ name: String?, _ minutes: Double = 75) throws -> TimerRun {
        try TimerRun(name: name, duration: TimeSpan(minutes, .minutes), start: start)
    }

    @Test func itSaysWhenTheTimerIsDone() throws {
        let gel = try #require(card(run("gel"), after: 20))
        #expect(gel.title == "Gel")
        #expect(gel.time == "15:15")
        #expect(!gel.isEstimate && !gel.isSpin)
        #expect(gel.lead == "Done at")
    }

    @Test func aRunPastMidnightHasTheDayItEnds() throws {
        let tonight = try #require(card(run("gel", 60)))
        let tomorrow = try #require(card(run("gel", 11 * 60)))
        #expect(tonight.day != tomorrow.day)
        #expect(tomorrow.time == "01:00")
    }

    /// The person's own name is never on it unless it was put there.
    @Test func onlyWhatWasTypedIsAdded() throws {
        let plain = try #require(card(run("spin"), line: "  ", from: " "))
        #expect(plain.line == nil && plain.from == nil)
        #expect(plain.isSpin)
        let signed = try #require(card(run("spin"), line: "Mine's the blue rotor", from: "Sam"))
        #expect(signed.spoken.contains("Mine's the blue rotor"))
        #expect(signed.spoken.hasSuffix("Sam"))
    }

    @Test func thereIsNoCardWithoutATime() throws {
        var paused = try run("gel")
        paused.pause(at: start)
        #expect(card(paused) == nil)
        #expect(card(try run("gel", 5), after: 6) == nil)
        // Somebody has to end the hold in the middle, so nobody knows when it is done.
        let held = TimerProgram(stages: [.init(steps: [.init(duration: TimeSpan(5, .minutes)), .init(), .init(duration: TimeSpan(5, .minutes))], repeats: 1)])
        #expect(card(try TimerRun(program: held, start: start)) == nil)
    }

    @Test func aMachineThatHeatsGivesAnEstimate() throws {
        let program = TimerProgram(stages: [.init(steps: [.init(temperature: Temperature(95, .celsius), duration: TimeSpan(5, .minutes))], repeats: 1)])
        let pcr = try #require(card(TimerRun(name: "PCR", program: program, start: start)))
        #expect(pcr.isEstimate)
        #expect(pcr.lead.contains("estimate"))
    }

    @Test func thePictureIsAPictureOfSomething() throws {
        let made = try #require(card(run("spin"), line: "Mine's the blue rotor", from: "Sam"))
        let image = try #require(UIImage(data: ShareCardPicture(card: made).png())?.cgImage)
        #expect(image.width == 1080)
        #expect(image.height > 400)
        // Paper, ink and highlighter at least, and not one flat color.
        var pixels = [UInt32](repeating: 0, count: 100 * 60)
        pixels.withUnsafeMutableBytes { bytes in
            CGContext(
                data: bytes.baseAddress, width: 100, height: 60, bitsPerComponent: 8, bytesPerRow: 400,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(image, in: CGRect(x: 0, y: 0, width: 100, height: 60))
        }
        #expect(Set(pixels).count > 50)
    }
}
