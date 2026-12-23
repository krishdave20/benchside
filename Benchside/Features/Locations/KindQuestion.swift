import SwiftUI

/// What a location is, and its size if it has spots. Only that, because the rest is filled in.
struct KindQuestion: View {
    @State var draft: LocationDraft
    @Environment(LocationBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    @State private var problem: LocationDraft.Problem?
    @AppStorage(SizeField.lastKey) private var lastSize = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(spacing: 0) {
                        ForEach(LocationKind.allCases) { kind in
                            KindRow(choice: kind, isPicked: draft.kind == kind) { draft.kind = kind }.padding(.vertical, 7)
                            // Right under the kind that was tapped, so nobody has to scroll to find it.
                            if draft.kind == kind, kind.hasSpots { size }
                        }
                    }
                    .sketchCard()
                    if let problem {
                        Label(LocationText().problem(problem), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                }
                .padding(20)
            }
            .placeList(title: draft.name)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("place.cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.text("place.done")) {
                        problem = draft.save(in: book, lastSize: &lastSize) { _ in dismiss() }
                    }
                    .disabled(draft.kind == nil)
                }
            }
        }
        .tint(Look.accent)
        .onChange(of: draft) { problem = nil }
    }

    private var size: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text("place.size")).font(.headline)
            Text(Copy.text("place.size.hint")).font(.footnote).foregroundStyle(Look.faintInk)
            SizeField(grid: $draft.grid)
        }
        .padding(.leading, 62)
        .padding(.bottom, 12)
    }
}
