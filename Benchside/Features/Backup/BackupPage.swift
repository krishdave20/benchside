import SwiftUI
import UniformTypeIdentifiers

/// Save everything to one file, or put such a file back.
struct BackupPage: View {
    @State private var isPicking = false
    @State private var picked: Picked?
    @State private var problem: String?
    @State private var copies: [BackupRestorer.Copy] = []
    @State private var unwanted: BackupRestorer.Copy?
    @AppStorage("backup.lastSaved") private var lastSaved = 0.0
    @Environment(LabDoor.self) private var door
    private let text = BackupText()

    struct Picked: Identifiable {
        let id = UUID()
        let backup: Backup
        let comparison: BackupComparison
    }

    var body: some View {
        SettingsScroll(title: "settings.backup") {
            VStack(alignment: .leading, spacing: 14) {
                Text(Copy.text("backup.what"))
                Text(Copy.text("backup.where"))
                Text(Copy.text("backup.open")).fontWeight(.semibold)
                SaveBackupButton(title: Copy.text("backup.save"), isProminent: true)
                ShareLink(
                    item: BackupToShare(restorer: door.restorer), preview: SharePreview(Copy.text("backup.file"))
                ) {
                    Text(Copy.text("backup.share")).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
                if lastSaved > 0 {
                    Text(Copy.text("backup.last", text.moment(Date(timeIntervalSinceReferenceDate: lastSaved))))
                        .font(.subheadline).foregroundStyle(Look.faintInk)
                }
            }
            .sketchCard()
            SettingsSection(title: "backup.restore.title") {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Copy.text("backup.restore.hint"))
                    Button { isPicking = true } label: {
                        Text(Copy.text("backup.restore.pick")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle())
                    // Any file can be picked, because some apps change the ending on the way. What it is
                    // gets checked afterwards.
                    .fileImporter(isPresented: $isPicking, allowedContentTypes: [.erlenBackup, .data], onCompletion: open)
                }
                .sketchCard()
            }
            if !copies.isEmpty {
                SettingsSection(title: "backup.copies.title") {
                    Text(Copy.text("backup.copies.hint"))
                    InkSheet(items: copies, hasIcon: false, row: row)
                }
            }
        }
        .onAppear { copies = door.restorer.copies }
        .sheet(item: $picked) { RestoreSheet(backup: $0.backup, comparison: $0.comparison) }
        .alert(
            Copy.text("backup.problem.title"), isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } }),
            presenting: problem
        ) { _ in
            Button(Copy.text("backup.ok")) {}
        } message: { Text($0) }
        .confirmationDialog(
            Copy.text("backup.copies.delete.title"),
            isPresented: Binding(get: { unwanted != nil }, set: { if !$0 { unwanted = nil } }), titleVisibility: .visible,
            presenting: unwanted
        ) { copy in
            Button(Copy.text("backup.copies.delete"), role: .destructive) {
                try? door.restorer.delete(copy)
                copies = door.restorer.copies
            }
            Button(Copy.text("backup.copies.keep"), role: .cancel) {}
        } message: { _ in
            Text(Copy.text("backup.copies.delete.body"))
        }
    }

    private func row(_ copy: BackupRestorer.Copy) -> some View {
        Menu {
            Button(Copy.text("backup.copies.restore"), systemImage: "arrow.uturn.backward") { open(.success(copy.url)) }
            ShareLink(item: copy.url) { Label(Copy.text("backup.share"), systemImage: "square.and.arrow.up") }
            Button(Copy.text("backup.copies.delete"), systemImage: "trash", role: .destructive) { unwanted = copy }
        } label: {
            HStack {
                Text(text.moment(copy.made)).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "ellipsis.circle").font(.title3).foregroundStyle(Look.accent).accessibilityHidden(true)
            }
            .padding(.horizontal, 20)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
    }

    private func open(_ result: Result<URL, any Error>) {
        guard let url = try? result.get() else { return problem = Copy.text("backup.problem.unreadable") }
        // Files outside the app need permission for as long as they are read.
        let isGuarded = url.startAccessingSecurityScopedResource()
        defer { if isGuarded { url.stopAccessingSecurityScopedResource() } }
        // Mapped, so a large film picked by mistake is not read into memory.
        guard let file = try? Data(contentsOf: url, options: .mappedIfSafe) else {
            return problem = Copy.text("backup.problem.unreadable")
        }
        do {
            let backup = try Backup.open(file, version: door.restorer.version)
            guard let here = try? door.restorer.stores.read(version: door.restorer.version) else {
                return problem = Copy.text("backup.failed.body")
            }
            picked = Picked(backup: backup, comparison: BackupComparison(backup, here: here))
        } catch {
            problem = text.problem(error)
        }
    }
}
