import SwiftUI

/// The person's name and initials. Both can be left empty, and nothing in the app waits for them.
struct MyNamePage: View {
    private enum Field { case name, initials }

    @FocusState private var focus: Field?
    @Environment(ProfileKeeper.self) private var keeper

    var body: some View {
        SettingsScroll(title: "settings.me") {
            VStack(alignment: .leading, spacing: 22) {
                field("me.name", prompt: Copy.text("me.optional"), text: name, .name)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                VStack(alignment: .leading, spacing: 8) {
                    // Empty shows the ones worked out from the name, which are used until others are typed.
                    field("me.initials", prompt: keeper.profile.initials ?? Copy.text("me.optional"), text: initials, .initials)
                        .textInputAutocapitalization(.characters)
                    if keeper.profile.typedInitials == nil, keeper.profile.initials != nil {
                        Text(Copy.text("me.initials.detail")).font(.subheadline).foregroundStyle(Look.faintInk)
                    }
                }
            }
            .autocorrectionDisabled()
            .submitLabel(.done)
            .sketchCard()
            Text(Copy.text("me.privacy")).foregroundStyle(Look.faintInk).padding(.horizontal, 8)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func field(_ title: String, prompt: String, text: Binding<String>, _ field: Field) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.text(title)).font(Look.title(.headline)).accessibilityHidden(true)
            TextField(Copy.text(title), text: text, prompt: Text(prompt))
                .focused($focus, equals: field)
                .inkField(isFocused: focus == field)
                .accessibilityLabel(Copy.text(title))
        }
    }

    private var name: Binding<String> {
        Binding(get: { keeper.profile.name ?? "" }, set: { keeper.profile.name = Self.saved($0) })
    }

    private var initials: Binding<String> {
        Binding(get: { keeper.profile.typedInitials ?? "" }, set: { keeper.profile.typedInitials = Self.saved($0) })
    }

    /// Nil for an empty field. Anything else is kept as typed, or a space between two names would
    /// be taken away before the second one is there.
    static func saved(_ text: String) -> String? { text.nilIfBlank == nil ? nil : text }
}
