import AVFAudio
import Foundation
import Testing

@testable import Benchside

/// Gives one sample for each sentence. A line with "broken" in it fails after the first.
private actor FakeSpeech: NaturalSpeechMaking {
    private(set) var unloads = 0
    private(set) var prepared: [NaturalVoice] = []

    func speech(for text: String, in voice: NaturalVoice) async throws -> AsyncThrowingStream<[Float], any Error> {
        AsyncThrowingStream { stream in
            for sentence in text.split(separator: ".") {
                if sentence.contains("broken") { return stream.finish(throwing: NaturalSpeechError.badAudio) }
                stream.yield([Float(sentence.count)])
            }
            stream.finish()
        }
    }

    func prepare(_ voice: NaturalVoice) { prepared.append(voice) }
    func unload() { unloads += 1 }
}

@MainActor private final class FakePlayer: SamplePlaying {
    private(set) var played: [[Float]] = []
    private(set) var stops = 0
    var isHeld = false
    private var held: CheckedContinuation<Void, Never>?
    var isPlaying: Bool { held != nil }

    func play(_ samples: [Float]) async throws {
        played.append(samples)
        if isHeld { await withCheckedContinuation { held = $0 } }
    }

    func stop() {
        stops += 1
        held?.resume()
        held = nil
    }
}

@MainActor @Suite struct NaturalSpeakerTests {
    private let maker = FakeSpeech()
    private let player = FakePlayer()

    private func speaker(rest: @escaping @Sendable () async -> Void = { try? await Task.sleep(for: .seconds(600)) }) -> NaturalSpeaker {
        NaturalSpeaker(maker: maker, player: player, rest: rest)
    }

    @Test func itSaysEverySentenceInOrder() async {
        #expect(await speaker().speak("One.Three", in: .heart))
        #expect(player.played == [[3], [5]])
    }

    @Test func aFaultIsReportedSoAnotherVoiceCanSayIt() async {
        #expect(await speaker().speak("One.broken", in: .heart) == false)
    }

    @Test(.timeLimit(.minutes(1))) func stoppingEndsTheLineAtOnce() async {
        let speaker = speaker()
        player.isHeld = true
        let line = Task { await speaker.speak("One.Two.Three", in: .heart) }
        while !player.isPlaying { await Task.yield() }
        speaker.stop()
        #expect(await line.value)
        #expect(player.played.count == 1)
    }

    @Test(.timeLimit(.minutes(1))) func aNewLineTakesOverFromTheOldOne() async {
        let speaker = speaker()
        player.isHeld = true
        let old = Task { await speaker.speak("One.Two", in: .heart) }
        while !player.isPlaying { await Task.yield() }
        player.isHeld = false
        #expect(await speaker.speak("Three", in: .emma))
        _ = await old.value
        #expect(player.played == [[3], [5]])
    }

    @Test(.timeLimit(.minutes(1))) func theMemoryIsFreedAfterAWhile() async {
        let speaker = speaker(rest: {})
        _ = await speaker.speak("One", in: .heart)
        while await maker.unloads == 0 { await Task.yield() }
    }

    @Test(.timeLimit(.minutes(1))) func gettingReadyLoadsTheVoiceAndLetsGoIfNothingIsSaid() async {
        let speaker = speaker(rest: {})
        speaker.getReady(for: .george)
        while await maker.unloads == 0 { await Task.yield() }
        while await maker.prepared != [.george] { await Task.yield() }
        #expect(player.played.isEmpty)
    }

    @Test func aWaveFileCanBeReadBack() throws {
        let samples = (0..<2400).map { sin(Float($0) / 10) * 1.2 }
        let player = try AVAudioPlayer(data: WaveFile.data(samples, rate: 24_000))
        #expect(abs(player.duration - 0.1) < 0.001)
        #expect(player.numberOfChannels == 1)
    }

    @Test func theFirstVoicesOnOfferAreNotAllAlike() {
        let first = VoiceStep.shortlist(NaturalVoice.allCases.map(\.option), chosen: nil)
        #expect(Set(first.map(\.language)) == ["en-US", "en-GB"])
        #expect(first.map(\.name) == ["Puck", "Heart", "Robin", "George", "Emma"])
    }

    @Test func aBlendIsTheAverage() throws {
        func voice(_ value: Float) throws -> VoiceStyles {
            try VoiceStyles(data: [Float](repeating: value, count: VoiceStyles.width).withUnsafeBytes { Data($0) })
        }
        let blend = try VoiceStyles(blending: [voice(1), voice(3)])
        #expect(blend.row(phonemeCount: 1) == [Float](repeating: 2, count: VoiceStyles.width))
        #expect(throws: NaturalSpeechError.badVoiceFile) { try VoiceStyles(blending: []) }
    }

    /// People pick a voice by ear, so no line may call Erlen he or she.
    @Test func noLineCallsErlenHeOrShe() throws {
        for table in Copy.tables {
            let url = try #require(Bundle.main.url(forResource: table, withExtension: "strings", subdirectory: nil, localization: "en"))
            let lines = try #require(NSDictionary(contentsOf: url) as? [String: Any])
            for (key, line) in lines {
                let words = Set("\(line)".lowercased().split { !$0.isLetter }.map(String.init))
                #expect(words.isDisjoint(with: ["he", "him", "his", "himself", "she", "her", "hers", "herself"]), "\(key): \(line)")
            }
        }
    }

    @Test func theLicensesAreInTheApp() {
        for license in CreditsPage.License.allCases { #expect(license.lines.count > 10, "\(license)") }
    }

    /// The real thing, wherever the voice files are. It makes sound data and plays none of it.
    @Test(.enabled(if: !NaturalVoice.installed().isEmpty, "built without the voice files"), .timeLimit(.minutes(2)))
    func everyVoiceSaysALabLine() async throws {
        #expect(NaturalVoice.installed() == NaturalVoice.allCases)
        let speech = BundledSpeech()
        for voice in NaturalVoice.allCases {
            var count = 0
            for try await samples in try await speech.speech(for: "Add 2 µL of EcoRI. Say no to change it.", in: voice) {
                count += samples.count
                #expect(samples.contains { abs($0) > 0.05 })
            }
            #expect((24_000 * 2...24_000 * 12).contains(count), "\(voice) made \(count) samples")
        }
        await speech.unload()
    }
}
