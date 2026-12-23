import SwiftUI

/// What the person calls their flask. The app is still Erlen, and so are the wake words, because no
/// other name has been tried with the recognizer.
enum FlaskName {
    static let key = "flaskName"
    static let usual = "Erlen"
    static let longest = 20

    static var current: String { shown(UserDefaults.standard.string(forKey: key) ?? "") }

    /// A blank name gives him his own back.
    static func shown(_ saved: String) -> String { saved.nilIfBlank.map { $0.trimmingCharacters(in: .whitespaces) } ?? usual }
}

/// One line to name him in.
struct FlaskNameField: View {
    @AppStorage(FlaskName.key) private var name = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField(Copy.text("look.name"), text: $name, prompt: Text(FlaskName.usual).foregroundStyle(Look.faintInk))
                .focused($isFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .inkField(isFocused: isFocused)
                .onChange(of: name) { if name.count > FlaskName.longest { name = String(name.prefix(FlaskName.longest)) } }
            Text(Copy.text("look.name.detail")).font(.subheadline).foregroundStyle(Look.faintInk)
        }
    }
}
