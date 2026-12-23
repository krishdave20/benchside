import SwiftUI

/// What is in a backup and what it would replace. Nothing changes until the last question is answered.
struct RestoreSheet: View {
    let backup: Backup
    let comparison: BackupComparison
    @State private var isAsking = false
    @Environment(\.dismiss) private var dismiss
    @Environment(LabDoor.self) private var door
    @Environment(SessionLog.self) private var log
    private let text = BackupText()

    var body: some View {
        NavigationStack {
            SettingsScroll(title: "backup.restore.title") {
                VStack(alignment: .leading, spacing: 10) {
                    Text(text.made(backup)).font(Look.title(.title3))
                    Text(Copy.text("backup.replaces"))
                    if log.isInSession { Text(Copy.text("backup.replaces.session")).fontWeight(.semibold) }
                    if comparison.unreadable > 0 { Text(text.unreadable(comparison.unreadable)) }
                }
                .sketchCard()
                RuledRows(items: comparison.lines) { SettingsText(title: text.name($0), text: text.counts($0)) }
                VStack(spacing: 14) {
                    SaveBackupButton(title: Copy.text("backup.saveFirst"))
                    Button { isAsking = true } label: { Text(Copy.text("backup.replace")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("backup.cancel")) { dismiss() } }
            }
            .alert(Copy.text("backup.replace.question"), isPresented: $isAsking) {
                Button(Copy.text("backup.replace"), role: .destructive) {
                    // Not tied to this sheet, which goes away with everything else.
                    Task { [door, backup] in await door.restore(backup) }
                    dismiss()
                }
                Button(Copy.text("backup.cancel"), role: .cancel) {}
            } message: {
                Text(Copy.text("backup.replace.body"))
            }
        }
        .tint(Look.accent)
    }
}

/// Up while the files change. There is nothing to press.
struct RestoringView: View {
    var body: some View {
        VStack(spacing: 24) {
            Labware(kind: .flask, mood: .thinking).frame(height: 150)
            Text(Copy.text("backup.working")).font(Look.title(.title2)).multilineTextAlignment(.center)
            Text(Copy.text("backup.working.body")).multilineTextAlignment(.center)
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Look.ink)
        .background { PageBackground() }
    }
}

/// The phone is probably full. Nobody can go on from here until one of the two buttons has worked,
/// because the next try would replace whatever was added.
struct RestoreStuckView: View {
    @Environment(LabDoor.self) private var door

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(Copy.text("backup.stuck.title")).font(Look.title()).accessibilityAddTraits(.isHeader)
                Text(Copy.text("backup.stuck.body"))
                Button { Task { await door.tryAgain() } } label: {
                    Text(Copy.text("backup.stuck.again")).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
                Button { Task { await door.putBack() } } label: {
                    Text(Copy.text("backup.stuck.putBack")).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
                if let copy = door.restorer.copyInUse {
                    ShareLink(item: copy) { Text(Copy.text("backup.stuck.share")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle())
                }
            }
            .padding(24)
        }
        .foregroundStyle(Look.ink)
        .background { PageBackground() }
    }
}
