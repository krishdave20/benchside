import SwiftUI

@main
struct ErlenApp: App {
    @State private var door = LabDoor()

    var body: some Scene {
        WindowGroup {
            Group {
                switch door.state {
                case .open(let app): app
                case .busy: RestoringView()
                case .stuck: RestoreStuckView()
                }
            }
            .environment(door)
            .task { await door.finishRestore() }
            .alert(
                Copy.text(door.outcome == .restored ? "backup.restored.title" : "backup.unchanged.title"),
                isPresented: Binding(get: { door.outcome != nil }, set: { if !$0 { door.outcome = nil } }),
                presenting: door.outcome
            ) { _ in
                Button(Copy.text("backup.ok")) {}
            } message: { outcome in
                Text(Copy.text(outcome == .restored ? "backup.restored.body" : "backup.unchanged.body"))
            }
        }
    }
}

/// Closes the app's files for a restore and opens them again afterwards.
///
/// The screens keep what they read in memory and save when they close, so none of them may be there
/// while the files change.
@MainActor @Observable final class LabDoor {
    enum State {
        case open(BenchsideApp), busy, stuck
    }

    private(set) var state: State
    /// How the last restore went, until the person has read it.
    var outcome: BackupRestorer.Outcome?
    @ObservationIgnored let restorer: BackupRestorer

    init(restorer: BackupRestorer = .standard(version: AppFacts.version ?? "0")) {
        self.restorer = restorer
        // A restore that was cut off comes first, before anything reads or changes the files.
        state = restorer.isUnfinished ? .busy : .open(BenchsideApp())
    }

    /// Finishes a restore that was cut off. Does nothing if there is none.
    func finishRestore() async {
        guard case .busy = state, restorer.isUnfinished else { return }
        await work { () throws(BackupRestorer.Stuck) in try restorer.finish() }
    }

    func restore(_ backup: Backup) async {
        guard case .open = state else { return }
        state = .busy
        await work { () throws(BackupRestorer.Stuck) in try restorer.restore(backup) }
    }

    func tryAgain() async {
        state = .busy
        await work { () throws(BackupRestorer.Stuck) in try restorer.finish() }
    }

    func putBack() async {
        state = .busy
        await work { () throws(BackupRestorer.Stuck) in try restorer.putBack() }
    }

    private func work(_ body: () throws(BackupRestorer.Stuck) -> BackupRestorer.Outcome) async {
        // Long enough for the old screens to close and save, and for this one to be seen. If the app is
        // closed meanwhile, nothing has begun yet.
        try? await Task.sleep(for: .seconds(1))
        do {
            let outcome = try body()
            Extras.readAgain()
            state = .open(BenchsideApp())
            self.outcome = outcome
        } catch {
            state = .stuck
        }
    }
}
