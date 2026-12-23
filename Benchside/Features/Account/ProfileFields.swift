import SwiftUI

/// A row that can be picked. The check mark says so too, never the color alone.
struct PickRow: View {
    let title: String
    var detail: String?
    let isPicked: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(.title3, design: .rounded, weight: .semibold))
                    if let detail { Text(detail).font(.subheadline).foregroundStyle(Look.faintInk) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "checkmark").font(.title3.bold()).foregroundStyle(Look.accent).opacity(isPicked ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .buzzes(.selection, trigger: isPicked)
    }
}

/// `Identifiable` lets a sheet of rows be made straight from the cases.
extension LabField: Identifiable { var id: Self { self } }
extension BenchWork: Identifiable { var id: Self { self } }
extension ResearchExperience: Identifiable { var id: Self { self } }

struct FieldPicker: View {
    @Binding var fields: Set<LabField>

    var body: some View {
        InkSheet(items: LabField.allCases, hasIcon: false) { field in
            PickRow(title: AccountText().field(field), isPicked: fields.contains(field)) {
                if fields.remove(field) == nil { fields.insert(field) }
            }
        }
    }
}

struct WorkPicker: View {
    @Binding var work: Set<BenchWork>

    var body: some View {
        InkSheet(items: BenchWork.allCases, hasIcon: false) { item in
            PickRow(title: AccountText().work(item), isPicked: work.contains(item)) {
                if work.remove(item) == nil { work.insert(item) }
            }
        }
    }
}

struct ExperiencePicker: View {
    @Binding var experience: ResearchExperience?

    var body: some View {
        InkSheet(items: ResearchExperience.allCases, hasIcon: false) { choice in
            // A second tap takes the answer back, because no answer is fine too.
            PickRow(title: AccountText().experience(choice), isPicked: experience == choice) {
                experience = experience == choice ? nil : choice
            }
        }
    }
}

/// One line of typing in a hand-drawn box.
struct ProfileLine: View {
    let title: String
    let prompt: String
    @Binding var text: String?
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(Look.title(.headline)).accessibilityHidden(true)
            TextField(title, text: typed, prompt: Text(prompt).foregroundStyle(Look.faintInk))
                .focused($isFocused)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .inkField(isFocused: isFocused)
                .accessibilityLabel(title)
        }
    }

    private var typed: Binding<String> {
        Binding(get: { text ?? "" }, set: { text = Self.saved($0) })
    }

    /// Nil when blank. Anything else is kept as typed, or the space between two names would be
    /// taken away before the second one is there.
    static func saved(_ text: String) -> String? { text.nilIfBlank == nil ? nil : text }
}

/// A title with something under it.
struct AccountSection<Content: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
                if let detail { Text(detail).foregroundStyle(Look.faintInk) }
            }
            content
        }
    }
}
