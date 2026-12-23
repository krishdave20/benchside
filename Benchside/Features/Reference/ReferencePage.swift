import Lexicon
import SwiftUI
import UIKit

/// The reference book by touch: one box, and the answer under it. It never goes online.
struct ReferencePage: View {
    let lexicon: LabLexicon
    @State private var book: Reference?
    @State private var isMissing = false
    @State private var words = ""
    /// Chosen from a list. Typing again lets go of it.
    @State private var picked: ReferenceEntry?
    @State private var done: Done?
    @State private var line = Int.random(in: 1...3)
    @FocusState private var isTyping: Bool
    @Environment(SessionLog.self) private var log
    @Environment(\.atBench) private var atBench
    private let text = ReferenceText()

    private enum Done: Hashable { case copied, kept }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                box
                if isMissing { Text(Copy.text("reference.missing")).sketchCard() }
                if let book { result(in: book) }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.immediately)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("reference.title"))
        .onChange(of: words) { (picked, done) = (nil, nil) }
        .task {
            guard book == nil else { return }
            book = try? Reference.bundled(lexicon: lexicon)
            isMissing = book == nil
        }
    }

    private var box: some View {
        HStack(spacing: 8) {
            TextField(Copy.text("reference.box"), text: $words, prompt: Text(Copy.text("reference.box.prompt")).foregroundStyle(Look.faintInk))
                .font(.title3)
                .focused($isTyping)
                .submitLabel(.search)
                // Both would rewrite a formula while it is being typed.
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !words.isEmpty {
                Button { words = "" } label: {
                    Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(Look.faintInk)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Copy.text("reference.clear"))
            }
        }
        .inkField(isFocused: isTyping)
        .background(Look.card, in: SketchBox(corner: 14))
    }

    // MARK: What it found

    @ViewBuilder private func result(in book: Reference) -> some View {
        if let picked {
            answer(picked)
        } else {
            switch ReferenceLookup(words, in: book) {
            case .blank: idle
            case .answer(let entry): answer(entry)
            case .choose(.mayBeShortName, let entries):
                Text(Copy.text("reference.choose.shortName", words.trimmed)).font(.title3)
                list(entries)
            case .choose(let reason, let entries):
                heading(Copy.text(reason == .spelling ? "reference.choose.spelling" : "reference.choose.which"))
                list(entries)
            case .matches(let entries): list(entries)
            case .cannotRead(let problem): Text(text.problem(problem)).font(.title3).sketchCard()
            case .nothing: nothing
            }
        }
    }

    private var idle: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(spacing: 14) {
                Labware(kind: .bottle, mood: .happy).frame(height: 116)
                Text(Copy.text("reference.idle.\(line)"))
                    .font(.system(.title3, design: .serif))
                    .foregroundStyle(Look.faintInk)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            heading(Copy.text("reference.try"))
            VStack(spacing: 12) {
                ForEach(1...3, id: \.self) { number in
                    let example = Copy.text("reference.try.\(number)")
                    Button { words = example } label: { Text(example).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle())
                }
            }
        }
    }

    private var nothing: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(Copy.text("reference.nothing", words.trimmed)).font(.title3)
            // Tagged as a question, so it turns up with the others to ask someone.
            keepButton("reference.keepQuestion", isProminent: true) { log.addNote(words, tags: [.question]) }
        }
        .sketchCard()
    }

    private func heading(_ words: String) -> some View {
        Text(words).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
    }

    private func list(_ entries: [ReferenceEntry]) -> some View {
        InkSheet(items: entries) { entry in
            Button {
                (picked, done) = (entry, nil)
                isTyping = false
            } label: { row(entry) }
        }
        .buttonStyle(PressStyle())
    }

    private func row(_ entry: ReferenceEntry) -> some View {
        // The formula tells two forms of a chemical apart. For the rest the main fact does.
        let detail = entry.facts.first.flatMap { $0.kind == .definition ? nil : $0.value }
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).font(.system(.title3, design: .rounded, weight: .semibold))
                if let detail { Text(text.screen(detail)).font(.subheadline).foregroundStyle(Look.faintInk) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            Image(systemName: "chevron.forward").font(.subheadline.weight(.bold)).foregroundStyle(Look.faintInk)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(minHeight: atBench ? 80 : 70)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.spokenName(entry))
        .accessibilityValue(detail.map(text.spoken) ?? "")
    }

    // MARK: Doing something with it

    private func answer(_ entry: ReferenceEntry) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ReferenceCard(entry: entry)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { buttons(entry) }
                VStack(spacing: 12) { buttons(entry) }
            }
        }
    }

    @ViewBuilder private func buttons(_ entry: ReferenceEntry) -> some View {
        Button {
            UIPasteboard.general.string = text.copy(entry)
            finish(.copied)
        } label: {
            Label(Copy.text(done == .copied ? "reference.copied" : "reference.copy"), systemImage: done == .copied ? "checkmark" : "doc.on.doc")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
        keepButton("reference.keep") { log.addNote(text.copy(entry)) }
    }

    /// Goes into the notebook, and into the session if one is running. Once is enough.
    private func keepButton(_ title: String, isProminent: Bool = false, keep: @escaping () -> Bool) -> some View {
        Button {
            if keep() { finish(.kept) }
        } label: {
            Label(Copy.text(done == .kept ? "reference.kept" : title), systemImage: done == .kept ? "checkmark" : "bookmark")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle(isProminent: isProminent))
        .disabled(done == .kept)
    }

    private func finish(_ what: Done) {
        done = what
        AccessibilityNotification.Announcement(Copy.text(what == .copied ? "reference.copied" : "reference.kept")).post()
    }
}
