import SwiftUI

/// How many samples, and how long.
struct StaggerRequest: Identifiable {
    let id = UUID()
    let name: String?
    let samples: Int
    let each: TimeSpan
}

/// Sets the gap between samples, and says what would collide before anything starts.
struct StaggerSheet: View {
    let name: String?
    let each: TimeSpan
    let start: (TimerProgram) -> Void
    @State private var samples: Int
    @AppStorage("timers.stagger.gap") private var gap = 30
    @Environment(\.dismiss) private var dismiss
    private let text = StaggerText()

    init(_ request: StaggerRequest, start: @escaping (TimerProgram) -> Void) {
        name = request.name
        each = request.each
        self.start = start
        _samples = State(initialValue: request.samples)
    }

    private var stagger: Stagger { Stagger(samples: samples, each: Int(each.value(in: .seconds)), gap: gap) }

    var body: some View {
        let stagger = stagger
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 14) {
                        SampleStepper(samples: $samples, lowest: Stagger.sampleRange.lowerBound)
                        Stepper(value: $gap, in: Stagger.gapRange, step: 5) {
                            Text(Copy.text("stagger.gap", text.time(stagger.gap))).monospacedDigit()
                        }
                        .accessibilityLabel(Copy.text("stagger.gap", text.spokenTime(stagger.gap)))
                        Text(Copy.text("stagger.gap.hint")).font(.footnote).foregroundStyle(Look.faintInk)
                    }
                    .sketchCard()
                    warnings(stagger)
                    Button {
                        start(stagger.program(name: text.name))
                        dismiss()
                    } label: { Text(Copy.text("stagger.start")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    moments(stagger)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("stagger.title", String(stagger.samples), text.time(stagger.each)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("timers.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
    }

    @ViewBuilder private func warnings(_ stagger: Stagger) -> some View {
        let collisions = stagger.collisions
        if let first = collisions.first {
            VStack(alignment: .leading, spacing: 12) {
                ProblemLabel(text: text.collision(first))
                    .accessibilityLabel(text.collision(first, spoken: true))
                if collisions.count > 1 {
                    Text(Copy.text("stagger.collision.more", String(collisions.count - 1))).foregroundStyle(Look.faintInk)
                }
                if let most = stagger.mostWithoutCollision {
                    Button { samples = most } label: {
                        Text(Copy.text("stagger.fewer", String(most))).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle())
                } else {
                    Text(Copy.text("stagger.tooShort")).foregroundStyle(Look.faintInk)
                }
            }
            .sketchCard()
        }
    }

    private func moments(_ stagger: Stagger) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Copy.text("stagger.order")).font(Look.title(.headline)).accessibilityAddTraits(.isHeader)
            ForEach(stagger.moments, id: \.at) { moment in
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text(TimerClock.text(TimeSpan(Double(moment.at), .seconds))).monospacedDigit().foregroundStyle(Look.accent)
                        .accessibilityLabel(text.spokenTime(moment.at))
                    Text(text.name(moment.signals))
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchCard()
    }
}

struct SampleStepper: View {
    @Binding var samples: Int
    var lowest = 1

    var body: some View {
        Stepper(value: $samples, in: lowest...Stagger.sampleRange.upperBound) {
            Text(Copy.text("stagger.samples", String(samples))).monospacedDigit()
        }
        .sensoryFeedback(.selection, trigger: samples)
    }
}

struct StaggerText {
    func name(_ signals: [Stagger.Signal]) -> String {
        let words = signals.map(name)
        guard let first = words.first, words.count > 1 else { return words.first ?? "" }
        return words.dropFirst().reduce(first) { Copy.text("stagger.both", $0, $1.prefix(1).lowercased() + $1.dropFirst()) }
    }

    func collision(_ collision: Stagger.Collision, spoken: Bool = false) -> String {
        let (first, second) = (name(collision.first), name(collision.second))
        if collision.apart == 0 { return Copy.text("stagger.collision.same", first, second) }
        let apart = spoken ? spokenTime(collision.apart) : time(collision.apart)
        return Copy.text("stagger.collision", first, second, apart)
    }

    func time(_ seconds: Int) -> String {
        guard seconds >= 60 else { return Copy.text("stagger.seconds", String(seconds)) }
        let minutes = Copy.text("plan.minutes", String(seconds / 60))
        return seconds % 60 == 0 ? minutes : minutes + " " + Copy.text("stagger.seconds", String(seconds % 60))
    }

    func spokenTime(_ seconds: Int) -> String { TimerClock.spoken(TimeSpan(Double(seconds), .seconds)) }

    private func name(_ signal: Stagger.Signal) -> String {
        switch signal {
        case .start(let sample): Copy.text("stagger.signal.start", String(sample))
        case .stop(let sample): Copy.text("stagger.signal.stop", String(sample))
        }
    }
}
