import SwiftUI

/// A pinned protocol, opened from the Bench tab.
struct PinnedProtocol: Hashable { let id: UUID }

extension View {
    /// Bottles and notes open in the same sheets as on their own pages.
    func pinSheets(_ pin: Binding<Pin?>) -> some View { modifier(PinSheets(pin: pin)) }
}

/// The page of a protocol, outside the Protocols tab. It has a small path of its own, because a copy
/// opens in its place and a deletion closes it.
struct PinnedProtocolPage: View {
    @State private var path: [UUID]
    @State private var following: RunLink?
    @Environment(\.dismiss) private var dismiss

    init(_ pinned: PinnedProtocol) { _path = State(initialValue: [pinned.id]) }

    var body: some View {
        Group {
            if let id = path.last { ProtocolPage(id: id, path: $path) { following = RunLink(id: $0) }.id(id) }
        }
        .onChange(of: path) { if path.isEmpty { dismiss() } }
        .fullScreenCover(item: $following) { FollowView(id: $0.id) }
    }
}

private struct PinSheets: ViewModifier {
    @Binding var pin: Pin?
    @State private var offer: UndoOffer?
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(SessionLog.self) private var log

    func body(content: Content) -> some View {
        content
            .offersUndo($offer)
            .sheet(item: bottle) { draft in StockEditor(draft: draft, deleted: { (offer, pin) = ($0, nil) }) }
            .sheet(item: note) { NoteSheet(editing: $0) }
    }

    private var bottle: Binding<StockDraft?> {
        Binding {
            if case .bottle(let id) = pin { shelf[id].map { StockDraft($0) } } else { nil }
        } set: { if $0 == nil { pin = nil } }
    }

    private var note: Binding<LogEntry?> {
        Binding { if case .note(let id) = pin { log.entry(id) } else { nil } } set: { if $0 == nil { pin = nil } }
    }
}
