import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Declared in Info.plist.
    static let erlenProtocol = UTType(exportedAs: "dev.benchside.protocol")
}

/// A protocol for the share sheet. The file is made when somebody picks where to send it.
struct ProtocolToShare: Transferable {
    let bench: BenchProtocol

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .erlenProtocol) { item in
            // A folder of its own, so two protocols with one name cannot meet.
            let folder = FileManager.default.temporaryDirectory.appending(path: "Sending/\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appending(path: ProtocolFile.fileName(for: item.bench.content.name))
            try ProtocolFile.write(item.bench).write(to: url)
            return SentTransferredFile(url)
        }
    }
}

struct ShareProtocolButton: View {
    let item: SavedProtocol

    var body: some View {
        ShareLink(item: ProtocolToShare(bench: item.bench), preview: SharePreview(item.content.name)) {
            Label(Copy.text("share.protocol"), systemImage: "square.and.arrow.up")
        }
    }
}

/// A protocol that somebody sent, to look over. Nothing is saved until they say so.
struct SharedCheckView: View {
    let content: ProtocolContent
    @State private var name: String
    let saved: (UUID) -> Void
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @State private var hasFailed = false
    @FocusState private var isNaming: Bool

    init(content: ProtocolContent, name: String? = nil, saved: @escaping (UUID) -> Void) {
        self.content = content
        self.saved = saved
        _name = State(initialValue: name ?? content.name)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                TextField(Copy.text("protocol.name"), text: $name, prompt: Text(Copy.text("protocol.name")).foregroundStyle(Look.faintInk))
                    .font(Look.title(.title3))
                    .submitLabel(.done)
                    .focused($isNaming)
                    .inkField(isFocused: isNaming)
                Text(Copy.text("share.check.hint")).foregroundStyle(Look.faintInk)
                if !content.notes.isBlank { Text(content.notes) }
                if !content.materials.isEmpty { MaterialsCard(materials: content.materials) }
                if content.steps.isEmpty { Text(Copy.text("share.check.noSteps")).font(.headline) }
                ForEach(Array(content.steps.enumerated()), id: \.element.id) { index, step in
                    StepCard(step: step, number: index + 1).sketchCard()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { saveBar }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("share.check.title"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: name) { hasFailed = false }
    }

    private var saveBar: some View {
        VStack(spacing: 10) {
            if hasFailed { ProblemLabel(text: Copy.text("protocol.check.name")) }
            Button(action: save) { Text(Copy.text("protocol.save")).frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle(isProminent: true))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .footOfPage()
    }

    private func save() {
        var content = content
        content.name = name.trimmed
        // The rest was checked when the file was read, so only a blank name can be refused.
        guard let id = try? library.add(content) else {
            hasFailed = true
            isNaming = true
            AccessibilityNotification.Announcement(Copy.text("protocol.check.name")).post()
            return
        }
        saved(id)
    }
}

/// Says what is wrong with a protocol file, and where.
struct ProtocolFileText {
    func words(_ error: ProtocolFile.ReadError) -> String {
        if case .newerFormat = error.problem { return Copy.text("share.bad.newer") }
        let reason = reason(error.problem)
        return Copy.text("share.bad") + " " + (error.place.isEmpty ? reason : Copy.text("share.bad.place", error.place, reason))
    }

    private func reason(_ problem: ProtocolFile.Problem) -> String {
        switch problem {
        case .notJSON: Copy.text("share.bad.notJSON")
        case .notAProtocolFile, .newerFormat: Copy.text("share.bad.other")
        case .missing: Copy.text("share.bad.missing")
        case .blank: Copy.text("share.bad.blank")
        case .unknownField: Copy.text("share.bad.unknownField")
        case .unknownChoice(let value): Copy.text("share.bad.value", value)
        case .givenTwice(let field): Copy.text("share.bad.twice", field)
        case .wrongKind: Copy.text("share.bad.kind")
        case .noUnit(let value): Copy.text("share.bad.noUnit", value)
        case .badNumber(let value): Copy.text("share.bad.number", value)
        case .unclearUnit(let unit): Copy.text("share.bad.unclearUnit", unit)
        case .wrongUnit(let unit): Copy.text("share.bad.wrongUnit", unit)
        case .notPositive: Copy.text("share.bad.notPositive")
        case .tooCold: Copy.text("share.bad.tooCold")
        case .badTimer: Copy.text("share.bad.timer")
        }
    }
}
