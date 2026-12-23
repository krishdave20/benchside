import SwiftUI

/// One saved protocol, laid out to read.
struct ProtocolPage: View {
    let id: UUID
    @Binding var path: [UUID]
    let follow: (UUID) -> Void
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(ProtocolDesk.self) private var desk
    @State private var action: ProtocolActions.Request?
    @State private var isEditing = false
    @State private var again: RunLink?
    @State private var offer: UndoOffer?
    @Environment(TimerBoard.self) private var board
    private let text = ProtocolText()

    var body: some View {
        // Gone for a moment while a deleted protocol's page closes.
        if let item = library[id] { page(item) }
    }

    private func page(_ item: SavedProtocol) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(item.content.name).font(Look.title(.largeTitle)).accessibilityAddTraits(.isHeader)
                Text(text.overview(item.content.steps)).foregroundStyle(Look.faintInk)
                if let notice = library.notice { Text(text.notice(notice)).font(.callout).sketchCard() }
                if !item.content.steps.isEmpty || desk.underWay(of: item.id) != nil { start(item) }
                PastRunsButton(protocolID: item.id)
                if !item.content.notes.isBlank { Text(item.content.notes) }
                if !item.content.materials.isEmpty { MaterialsCard(materials: item.content.materials, protocolID: item.id) }
                BeforeStartCard(content: item.content)
                if item.content.steps.isEmpty {
                    Button { isEditing = true } label: {
                        Label(Copy.text("protocol.addSteps"), systemImage: "plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                }
                if let origin = item.origin { OriginCard(item: item, origin: origin) }
                ForEach(Array(item.content.steps.enumerated()), id: \.element.id) { index, step in
                    VStack(alignment: .leading, spacing: 6) {
                        StepCard(step: step, number: index + 1)
                        StepHelpRow(step: step, offers: StepHelps.of(step).offers, isQuiet: true) { time(step, $0) }
                            // In line with the words above it.
                            .padding(.leading, 38)
                    }
                    .sketchCard()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button(Copy.text("protocol.edit")) { isEditing = true }
                Menu { ProtocolMenu(item: item, request: $action) { path = [$0] } } label: { Label(Copy.text("protocol.more"), systemImage: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $isEditing) { ProtocolEditor(id: item.id, content: item.content) }
        .startsAgain($again)
        .offersUndo($offer)
        .modifier(ProtocolActions(item: item, request: $action) { path = [] })
    }

    /// Times a step without following the protocol. It is an ordinary timer, named after the step.
    private func time(_ step: ProtocolStep, _ program: TimerProgram) {
        guard let timer = try? board.start(name: step.name, program: program) else { return }
        offer = UndoOffer(words: Copy.text("protocol.help.started", text.timer(program).screen)) { [board] in board.remove(timer) }
    }

    /// Starts a run, or goes back to the one under way.
    private func start(_ item: SavedProtocol) -> some View {
        let open = desk.underWay(of: item.id)
        return VStack(alignment: .leading, spacing: 8) {
            Button { if let run = try? desk.start(item) { follow(run) } } label: {
                Label(Copy.text(open == nil ? "protocol.run.start" : "protocol.run.resume"), systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            if let open {
                Text(RunText().place(open.run)).font(.subheadline).foregroundStyle(Look.faintInk)
            } else if let last = desk.lastRun(of: item.id) {
                Button { again = RunLink(id: last.id) } label: {
                    Label(Copy.text("again.title"), systemImage: "arrow.clockwise").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
            }
        }
    }
}

/// What a protocol needs, with the amounts.
struct MaterialsCard: View {
    let materials: [Material]
    /// Nil where nothing is saved yet, or where it is only looked over.
    var protocolID: UUID?
    private let text = ProtocolText()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.text("protocol.materials")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            ForEach(materials) { material in
                VStack(alignment: .leading, spacing: 2) {
                    Text(material.name).font(.headline)
                    let amounts = text.material(material)
                    if !amounts.isEmpty {
                        Text(amounts).font(Look.number(.subheadline))
                            .accessibilityLabel(text.material(material, spoken: true))
                    }
                    if !material.notes.isBlank { Text(material.notes).font(.subheadline).foregroundStyle(Look.faintInk) }
                }
                .accessibilityElement(children: .combine)
                if protocolID != nil { MaterialBottleLine(material: material) }
            }
            if let protocolID { GetOutButton(protocolID: protocolID) }
        }
        .sketchCard()
    }
}
