import SwiftUI
import UIKit

extension Reference {
    /// The parts of the book, in reading order. A formula somebody typed is in none of them.
    static let chapters: [ReferenceEntry.Kind] = [.chemical, .element, .constant, .prefix, .term]

    /// Elements and prefixes keep their own order. The rest go by name.
    func chapter(_ kind: ReferenceEntry.Kind) -> [ReferenceEntry] {
        let found = entries.filter { $0.kind == kind }
        switch kind {
        case .element, .prefix: return found
        default: return found.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }
}

/// The table of contents. A chapter with nothing in it is left out.
struct ReferenceChapters: View {
    let book: Reference

    private struct Chapter: Identifiable {
        let id: ReferenceEntry.Kind
        let entries: [ReferenceEntry]
    }

    var body: some View {
        let chapters = Reference.chapters.map { Chapter(id: $0, entries: book.chapter($0)) }.filter { !$0.entries.isEmpty }
        VStack(alignment: .leading, spacing: 16) {
            Text(Copy.text("reference.chapters")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            InkSheet(items: chapters) { chapter in
                NavigationLink { ReferenceChapterPage(kind: chapter.id, entries: chapter.entries) } label: {
                    HStack(spacing: 12) {
                        Text(Copy.text("reference.chapter.\(chapter.id.rawValue)"))
                            .font(.system(.title3, design: .rounded, weight: .semibold))
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Text(String(chapter.entries.count)).monospacedDigit().foregroundStyle(Look.faintInk)
                        Image(systemName: "chevron.forward").font(.subheadline.weight(.bold)).foregroundStyle(Look.faintInk)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 20)
                    .frame(minHeight: 64)
                    .contentShape(Rectangle())
                }
            }
            .buttonStyle(PressStyle())
        }
    }
}

/// Everything in one chapter.
struct ReferenceChapterPage: View {
    let kind: ReferenceEntry.Kind
    let entries: [ReferenceEntry]

    var body: some View {
        // A list makes its rows as they come into view, which matters for 118 elements.
        List {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                NavigationLink { ReferenceEntryPage(entry: entry) } label: { ReferenceRow(entry: entry, isInList: true) }
                    .onSheet(row: index, of: entries.count, hasIcon: false)
            }
        }
        .inkList()
        .navigationTitle(Copy.text("reference.chapter.\(kind.rawValue)"))
    }
}

struct ReferenceEntryPage: View {
    let entry: ReferenceEntry

    var body: some View {
        ScrollView { ReferenceAnswerView(entry: entry).padding(20) }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            // The card below has the name.
            .navigationTitle(Copy.text("reference.title"))
            .navigationBarTitleDisplayMode(.inline)
    }
}

struct ReferenceRow: View {
    let entry: ReferenceEntry
    /// A list brings its own arrow and margins.
    var isInList = false
    @Environment(\.atBench) private var atBench
    private let text = ReferenceText()

    var body: some View {
        // The formula tells two forms of a chemical apart. For the rest the main fact does.
        let detail = entry.facts.first.flatMap { $0.kind == .definition ? nil : $0.value }
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).font(.system(.title3, design: .rounded, weight: .semibold))
                if let detail { Text(text.screen(detail)).font(.subheadline).foregroundStyle(Look.faintInk) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            if !isInList {
                Image(systemName: "chevron.forward").font(.subheadline.weight(.bold)).foregroundStyle(Look.faintInk)
            }
        }
        .padding(.horizontal, isInList ? 0 : 20)
        .padding(.vertical, isInList ? 4 : 12)
        .frame(minHeight: isInList ? 44 : atBench ? 80 : 70)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.spokenName(entry))
        .accessibilityValue(detail.map(text.spoken) ?? "")
    }
}

/// An entry, with ways to copy it and keep it.
struct ReferenceAnswerView: View {
    let entry: ReferenceEntry
    @State private var isCopied = false
    @State private var isKept = false
    @Environment(SessionLog.self) private var log
    private let text = ReferenceText()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ReferenceCard(entry: entry)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { buttons }
                VStack(spacing: 12) { buttons }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button {
            UIPasteboard.general.string = text.copy(entry)
            isCopied = true
            AccessibilityNotification.Announcement(Copy.text("reference.copied")).post()
        } label: {
            Label(Copy.text(isCopied ? "reference.copied" : "reference.copy"), systemImage: isCopied ? "checkmark" : "doc.on.doc")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
        KeepReferenceButton(title: "reference.keep", isKept: $isKept) { log.addNote(text.copy(entry)) }
    }
}

/// Goes into the notebook, and into the session if one is running. Once is enough.
struct KeepReferenceButton: View {
    let title: String
    @Binding var isKept: Bool
    var isProminent = false
    let keep: () -> Bool

    var body: some View {
        Button {
            guard keep() else { return }
            isKept = true
            AccessibilityNotification.Announcement(Copy.text("reference.kept")).post()
        } label: {
            Label(Copy.text(isKept ? "reference.kept" : title), systemImage: isKept ? "checkmark" : "bookmark")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle(isProminent: isProminent))
        .disabled(isKept)
    }
}
