import Lexicon
import SwiftUI

/// The reference book by touch: one box, and the answer under it. It never goes online.
struct ReferencePage: View {
    let lexicon: LabLexicon
    @State private var book: Reference?
    @State private var isMissing = false
    @State private var words = ""
    /// Chosen from a list. Typing again lets go of it.
    @State private var picked: ReferenceEntry?
    @State private var isKept = false
    @State private var line = Int.random(in: 1...3)
    @FocusState private var isTyping: Bool
    @Environment(SessionLog.self) private var log
    private let text = ReferenceText()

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
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: words) { (picked, isKept) = (nil, false) }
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
            ReferenceAnswerView(entry: picked).id(picked.id)
        } else {
            switch ReferenceLookup(words, in: book) {
            case .blank: idle(book)
            case .answer(let entry): ReferenceAnswerView(entry: entry).id(entry.id)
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

    private func idle(_ book: Reference) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(spacing: 14) {
                Labware(kind: .bottle, mood: .happy).frame(height: 116)
                Text(Copy.text("reference.idle.\(line)"))
                    .font(.system(.title3, design: .serif))
                    .foregroundStyle(Look.faintInk)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            ReferenceChapters(book: book)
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
            KeepReferenceButton(title: "reference.keepQuestion", isKept: $isKept, isProminent: true) {
                log.addNote(words, tags: [.question])
            }
        }
        .sketchCard()
    }

    private func heading(_ words: String) -> some View {
        Text(words).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
    }

    private func list(_ entries: [ReferenceEntry]) -> some View {
        InkSheet(items: entries, hasIcon: false) { entry in
            Button {
                (picked, isKept) = (entry, false)
                isTyping = false
            } label: { ReferenceRow(entry: entry) }
        }
        .buttonStyle(PressStyle())
    }
}
