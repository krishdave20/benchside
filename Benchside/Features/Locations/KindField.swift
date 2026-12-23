import SwiftUI

/// What a location is. Leaving it out is fine.
struct KindField: View {
    @Binding var kind: LocationKind?
    @State private var isPicking = false

    var body: some View {
        let name = kind.map { Copy.text("place.kind.\($0.rawValue)") } ?? Copy.text("place.kind.none")
        Button { isPicking = true } label: {
            HStack(spacing: 12) {
                if let kind { KindDrawing(kind: kind).frame(width: 34, height: 34) }
                Text(name).foregroundStyle(kind == nil ? Look.faintInk : Look.ink)
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward").font(.caption.bold()).foregroundStyle(Look.accent)
            }
            .inkField()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.text("place.kind"))
        .accessibilityValue(name)
        .sheet(isPresented: $isPicking) { KindPicker(kind: $kind) }
    }
}

private struct KindPicker: View {
    @Binding var kind: LocationKind?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                let choices = [nil] + LocationKind.allCases.map(Optional.some)
                ForEach(Array(choices.enumerated()), id: \.offset) { index, choice in
                    row(choice).onSheet(row: index, of: choices.count, hasIcon: choice != nil)
                }
            }
            .placeSheets(title: Copy.text("place.kind"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("place.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
    }

    private func row(_ choice: LocationKind?) -> some View {
        KindRow(choice: choice, isPicked: kind == choice) {
            kind = choice
            dismiss()
        }
    }
}

/// One kind to pick, with its drawing.
struct KindRow: View {
    let choice: LocationKind?
    let isPicked: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            HStack(spacing: 16) {
                if let choice { KindDrawing(kind: choice).frame(width: 46, height: 46) }
                Text(Copy.text("place.kind.\(choice?.rawValue ?? "none")"))
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                Spacer(minLength: 8)
                if isPicked { Image(systemName: "checkmark").font(.headline).foregroundStyle(Look.accent) }
            }
            .frame(minHeight: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

/// Rows and columns of a box. Nothing is picked until the person picks it. The size they used last
/// comes first.
struct SizeField: View {
    static let lastKey = "place.lastSize"
    @Binding var grid: GridShape?
    @AppStorage(lastKey) private var last = ""
    @State private var isOwn = false

    static func choices(last: String) -> [GridShape] {
        let usual = [GridShape(rows: 9, columns: 9), GridShape(rows: 10, columns: 10), GridShape(rows: 8, columns: 12)]
        guard let last = GridShape(text: last) else { return usual }
        return [last] + usual.filter { $0 != last }
    }

    var body: some View {
        let choices = Self.choices(last: last)
        let own = isOwn || grid.map { !choices.contains($0) } ?? false
        VStack(spacing: 0) {
            ForEach(choices, id: \.self) { size in
                row(LocationText().size(size), spoken: LocationText().spokenSize(size), isPicked: !own && grid == size) {
                    isOwn = false
                    grid = size
                }
            }
            row(Copy.text("place.size.own"), isPicked: own) {
                isOwn = true
                grid = grid ?? choices.first
            }
            if own, let grid {
                stepper("place.size.rows", grid.rows, GridShape.rowLimit) { self.grid = GridShape(rows: $0, columns: grid.columns) }
                stepper("place.size.columns", grid.columns, GridShape.columnLimit) { self.grid = GridShape(rows: grid.rows, columns: $0) }
            }
        }
    }

    private func row(_ words: String, spoken: String? = nil, isPicked: Bool, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            HStack {
                Text(words).font(.system(.title3, design: .rounded, weight: .semibold)).monospacedDigit()
                Spacer(minLength: 8)
                Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                    .font(.title3.bold())
                    .foregroundStyle(isPicked ? Look.accent : Look.faintInk)
            }
            .frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken ?? words)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private func stepper(_ name: String, _ value: Int, _ limits: ClosedRange<Int>, set: @escaping @MainActor (Int) -> Void) -> some View {
        Stepper(value: Binding(get: { value }, set: set), in: limits) {
            Text("\(Copy.text(name)): \(value)").monospacedDigit()
        }
        .frame(minHeight: 54)
    }
}
