import SwiftUI

/// Under a recipe: "Made it" writes the batch in the Notebook. After that comes the bottle, for
/// whoever wants one.
struct MadeIt: View {
    let recipe: Recipe
    let check: RecipeCheck
    let volume: Volume
    /// The entry in the Notebook, once this much has been made.
    @Binding var made: LogEntry.ID?
    @Environment(LocationBook.self) private var book
    @Environment(SessionLog.self) private var log
    @Environment(ProfileKeeper.self) private var profile

    var body: some View {
        if let made {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    if log.isNotSaved { LogNotice() } else { Label(Copy.text("calc.kept"), systemImage: "checkmark").font(.headline) }
                    Spacer(minLength: 8)
                    Button(Copy.text("undo")) {
                        log.takeBack(made)
                        self.made = nil
                    }
                    .buttonStyle(InkButtonStyle())
                }
                SaveAsBottle(draft: StockDraft(called: recipe.name, initials: profile.profile.initials))
            }
            .sketchCard()
        } else {
            Button(action: keep) { Text(Copy.text("recipe.made")).frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle(isProminent: true))
        }
    }

    private func keep() {
        let labels = StockText(places: book.list)
        made = log.keepEntry(LoggedCalculation(check.made(volume) { labels.label($0) }, reagent: recipe.name))
        if made != nil, !log.isNotSaved { AccessibilityNotification.Announcement(Copy.text("calc.kept")).post() }
    }
}
