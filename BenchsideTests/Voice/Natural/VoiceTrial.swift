@preconcurrency import Darwin
import Foundation

@testable import Benchside

/// Measures how fast the natural voices are on this phone, and how much memory they take.
struct VoiceTrial {
    /// Where the model files go: the app's Documents folder, in `voice-trial`.
    static let folder = URL.documentsDirectory.appending(path: "voice-trial")
    static let models = ["model_q8f16.onnx", "model_fp16.onnx"]
    static let voiceFile = "af_heart.bin"
    static let tokenizerFile = "tokenizer.json"

    struct Phrase {
        let name: String
        let phonemes: String
    }

    static let phrases = [
        // "Timer set for five minutes!"
        Phrase(name: "short", phonemes: "tˈIməɹ sˈɛt fɔɹ fˈIv mˈɪnəts!"),
        // "Your digest has four minutes left, so there's time for a stretch. For 250 milliliters of
        // media, add 250 microliters of kanamycin. Did you label that tube?"
        Phrase(
            name: "long",
            phonemes: """
                jʊɹ dˈIʤˌɛst hæz fˈɔɹ mˈɪnəts lˈɛft, sˌO ðɛɹz tˈIm fɔɹ ɐ stɹˈɛʧ. \
                fɔɹ tˈu hˈʌndɹəd fˈɪfti mˈɪləlˌiɾəɹz ʌv mˈidiə, \
                ˈæd tˈu hˈʌndɹəd fˈɪfti mˈIkɹOlˌiɾəɹz ʌv kˌænəmˈIsɪn. \
                dˈɪd ju lˈAbəl ðˈæt tˈub?
                """),
    ]

    var folder = Self.folder
    var rounds = 3
    var threads = 2

    static func found(in folder: URL = folder) -> [String] {
        func exists(_ name: String) -> Bool {
            FileManager.default.fileExists(atPath: folder.appending(path: name).path)
        }
        return exists(voiceFile) && exists(tokenizerFile) ? models.filter(exists) : []
    }

    struct Run {
        var firstSound = 0.0
        var work = 0.0
        var processor = 0.0
        var speech = 0.0
        var loudest: Float = 0
    }

    /// Measures one model and returns the lines for the log.
    func measure(_ model: String) async throws -> [String] {
        let tokens = try PhonemeTokens(
            tokenizerJSON: Data(contentsOf: folder.appending(path: Self.tokenizerFile)))
        let voice = try VoiceStyles(data: Data(contentsOf: folder.appending(path: Self.voiceFile)))
        let maker = NaturalSpeechMaker(
            model: folder.appending(path: model), phonemeTokens: tokens, threads: threads)
        var lines = ["\(model), \(threads) threads"]
        let before = Memory.now()

        let loading = MemoryWatch()
        let start = ContinuousClock.now
        try await maker.prepare()
        let load = (ContinuousClock.now - start) / .seconds(1)
        lines.append("  load: \(two(load)) s, peak memory \(loading.stop()) MB, \(before) MB before")

        for phrase in Self.phrases {
            let watch = MemoryWatch()
            var runs: [Run] = []
            for _ in 0..<rounds { runs.append(try await run(phrase, with: maker, voice: voice)) }
            let peak = watch.stop()
            for (label, run) in [("first run", runs[0]), ("typical ", runs.sorted { $0.work < $1.work }[rounds / 2])] {
                lines.append(
                    "  \(phrase.name), \(label): first sound after \(two(run.firstSound)) s, "
                        + "\(two(run.work / run.speech)) s of work per second of speech "
                        + "(\(two(run.processor / run.speech)) s of processor time), "
                        + "\(two(run.speech)) s of speech, loudest sample \(two(Double(run.loudest)))")
            }
            lines.append("  \(phrase.name): peak memory \(peak) MB")
        }
        lines.append("  voices tried: \(await tryVoices(with: maker))")
        await maker.unload()
        lines.append("  after unloading: \(Memory.now()) MB, heat: \(heat)")
        return lines
    }

    /// Says the long phrase in one piece with every voice file in the folder. On a Mac the fp16
    /// model fails for some voices, so this shows whether a phone does the same.
    private func tryVoices(with maker: NaturalSpeechMaker) async -> String {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var results: [String] = []
        for file in files.sorted(by: { $0.path < $1.path }) where file.pathExtension == "bin" {
            let name = file.deletingPathExtension().lastPathComponent
            do {
                let voice = try VoiceStyles(data: Data(contentsOf: file))
                for phrase in Self.phrases { _ = try await maker.samples(for: phrase.phonemes, voice: voice) }
                results.append("\(name) fine")
            } catch {
                results.append("\(name) FAILED (\(error))")
            }
        }
        return results.joined(separator: ", ")
    }

    private func run(_ phrase: Phrase, with maker: NaturalSpeechMaker, voice: VoiceStyles) async throws -> Run {
        var run = Run()
        let start = ContinuousClock.now
        let processor = Self.processorSeconds()
        for try await samples in maker.speech(for: phrase.phonemes, voice: voice) {
            if run.speech == 0 { run.firstSound = (ContinuousClock.now - start) / .seconds(1) }
            run.speech += Double(samples.count) / NaturalSpeechMaker.sampleRate
            run.loudest = max(run.loudest, samples.lazy.map(abs).max() ?? 0)
        }
        run.work = (ContinuousClock.now - start) / .seconds(1)
        run.processor = Self.processorSeconds() - processor
        return run
    }

    private func two(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(2))) }

    private var heat: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: "normal"
        case .fair: "fair"
        case .serious: "serious"
        case .critical: "critical"
        @unknown default: "unknown"
        }
    }

    /// Time spent by all threads of this process.
    private static func processorSeconds() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        return [usage.ru_utime, usage.ru_stime].reduce(0) { $0 + Double($1.tv_sec) + Double($1.tv_usec) / 1e6 }
    }
}

enum Memory {
    /// Megabytes counted against this app. iOS closes an app when this number gets too high.
    static func now() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint / 1_000_000) : 0
    }
}

/// Looks at the memory every few milliseconds on a thread of its own and keeps the highest value.
/// The system also keeps a peak, but only one for the whole life of the app, which would hide the
/// smaller model behind the larger one.
final class MemoryWatch: @unchecked Sendable {
    // The lock is what makes `@unchecked Sendable` true.
    private let lock = NSLock()
    private var highest = Memory.now()
    private var isRunning = true

    init() {
        Thread.detachNewThread { [self] in
            while look() { usleep(3_000) }
        }
    }

    private func look() -> Bool {
        let now = Memory.now()
        return lock.withLock {
            highest = max(highest, now)
            return isRunning
        }
    }

    func stop() -> Int {
        lock.withLock {
            isRunning = false
            return highest
        }
    }
}
