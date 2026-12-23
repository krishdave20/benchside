import Foundation

/// What a backup holds next to what is on the phone, to look at before a restore.
struct BackupComparison {
    struct Line: Identifiable, Equatable {
        /// The name of a file, as in `ItemFile`, or of the timers.
        let id: String
        /// Nil if the backup is from before the app had this kind of thing.
        let inFile: Int?
        let here: Int
    }

    let lines: [Line]
    /// Things in the backup that this version of the app can't read.
    let unreadable: Int

    init(_ backup: Backup, here: Backup) {
        var lines = ItemFile.allCases.map {
            Line(id: $0.rawValue, inFile: backup.items[$0.rawValue]?.count, here: here.items[$0.rawValue]?.count ?? 0)
        }
        lines.append(Line(id: TimerStore.name, inFile: backup.timers.count, here: here.timers.count))
        self.lines = lines.filter { $0.inFile ?? 0 > 0 || $0.here > 0 }
        let items = ItemFile.allCases.reduce(0) { sum, file in
            sum + (backup.items[file.rawValue] ?? []).count { !file.canRead($0.data) }
        }
        unreadable = items + backup.timers.count { !ItemFile.reads(TimerRun.self, $0.data) }
    }
}

extension ItemFile {
    /// True if it is the kind of thing this file holds. A new file has to say here what that is.
    func canRead(_ data: Data) -> Bool {
        switch self {
        case .stocks: Self.reads(Stock.self, data)
        case .sessions: Self.reads(Session.self, data)
        case .notes: Self.reads(LogEntry.self, data)
        case .topics: Self.reads(Topic.self, data)
        case .locations: Self.reads(Location.self, data)
        case .protocols: Self.reads(SavedProtocol.self, data)
        case .runs: Self.reads(FollowedRun.self, data)
        case .noteMarks: Self.reads(NoteMark.self, data)
        case .meetings: Self.reads(LabMeeting.self, data)
        case .methods: Self.reads(MethodsDraft.self, data)
        case .pipettes: Self.reads(Pipette.self, data)
        case .tubes: Self.reads(Tube.self, data)
        case .mixes: Self.reads(MixSheet.self, data)
        case .kits: Self.reads(ReagentKit.self, data)
        case .low: Self.reads(LowItem.self, data)
        case .recipes: Self.reads(Recipe.self, data)
        case .plates: Self.reads(PlateSheet.self, data)
        }
    }

    static func reads<Item: Decodable>(_: Item.Type, _ data: Data) -> Bool {
        (try? JSONDecoder().decode(Item.self, from: data)) != nil
    }
}

/// Words for backing up and restoring.
struct BackupText {
    func name(_ line: BackupComparison.Line) -> String { Copy.text("backup.part.\(line.id)") }

    func counts(_ line: BackupComparison.Line) -> String {
        guard let inFile = line.inFile else { return Copy.text("backup.counts.unknown", String(line.here)) }
        return Copy.text("backup.counts", String(inFile), String(line.here))
    }

    func made(_ backup: Backup) -> String { Copy.text("backup.made", moment(backup.made), backup.app) }

    func moment(_ date: Date) -> String { date.formatted(date: .long, time: .shortened) }

    func problem(_ problem: Backup.Problem) -> String {
        switch problem {
        case .notABackup: Copy.text("backup.problem.notABackup")
        case .damaged: Copy.text("backup.problem.damaged")
        case .newer: Copy.text("backup.problem.newer")
        }
    }

    func unreadable(_ count: Int) -> String {
        count == 1 ? Copy.text("backup.unreadable.one") : Copy.text("backup.unreadable.other", String(count))
    }
}
