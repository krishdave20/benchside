import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Declared in Info.plist.
    static let erlenBackup = UTType(exportedAs: "dev.benchside.backup")
}

/// What the system's save sheet writes out.
struct BackupDocument: FileDocument {
    static let readableContentTypes = [UTType.erlenBackup]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

/// A backup for the share sheet. It is made when somebody picks where to send it.
struct BackupToShare: Transferable {
    let restorer: BackupRestorer

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .erlenBackup) { item in try await item.restorer.file() }
            .suggestedFileName("\(BackupRestorer.name("Erlen", .now)).\(BackupRestorer.ending)")
    }
}

extension BackupRestorer {
    /// Everything on the phone now, as one file.
    func file() throws -> Data { try stores.read(version: version).file() }
}

/// A button that makes a backup and asks where to save it.
struct SaveBackupButton: View {
    let title: String
    var isProminent = false
    @State private var document: BackupDocument?
    @State private var hasFailed = false
    @AppStorage("backup.lastSaved") private var lastSaved = 0.0
    @Environment(LabDoor.self) private var door

    var body: some View {
        Button {
            do { document = BackupDocument(data: try door.restorer.file()) } catch { hasFailed = true }
        } label: {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle(isProminent: isProminent))
        .fileExporter(
            isPresented: Binding(get: { document != nil }, set: { if !$0 { document = nil } }), document: document,
            contentType: .erlenBackup, defaultFilename: BackupRestorer.name("Erlen", .now)
        ) { result in
            switch result {
            case .success: lastSaved = Date.now.timeIntervalSinceReferenceDate
            case .failure: hasFailed = true
            }
        }
        .alert(Copy.text("backup.failed.title"), isPresented: $hasFailed) {
            Button(Copy.text("backup.ok")) {}
        } message: {
            Text(Copy.text("backup.failed.body"))
        }
    }
}
