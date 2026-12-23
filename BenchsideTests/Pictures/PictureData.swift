import Foundation

@testable import Benchside

/// Neutral words and numbers. None of them is a real protocol, bottle or experiment.
enum PictureData {
    static func minutes(_ value: Double) -> TimerProgram { .single(TimeSpan(value, .minutes)) }

    static let example = ProtocolContent(
        name: "Example protocol", notes: "Made up for a picture.",
        materials: [
            Material(name: "Buffer A", amount: Volume(500, .microliters).recorded),
            Material(name: "Buffer B", amount: Volume(1.5, .milliliters).recorded, notes: "From the cold room"),
        ],
        steps: [
            ProtocolStep(name: "Label the tubes", notes: "Lids and sides.", why: "So nobody has to guess which is which later."),
            ProtocolStep(
                name: "Add Buffer A and mix", notes: "Keep the tubes on ice.", timer: minutes(5),
                temperature: Temperature(4, .celsius)),
            ProtocolStep(
                name: "Warm the tubes in a heat block", timer: .waits([StepWait(time: TimeSpan(10, .minutes), count: 3)]),
                temperature: Temperature(37, .celsius)),
            ProtocolStep(name: "Spin", timer: minutes(1), speed: .force(CentrifugalForce(1000, .timesGravity))),
            ProtocolStep(name: "Write down what you see"),
        ])

    /// Its times and numbers are only in the words.
    static let wordy = ProtocolContent(
        name: "Example in words",
        steps: [
            ProtocolStep(name: "Dilute the blue stock to 2 mM", notes: "Mix well, then wait 5 minutes."),
            ProtocolStep(name: "Let it stand", notes: "Leave on the bench for 20 to 30 min."),
            ProtocolStep(name: "Store", notes: "Leave overnight."),
        ])
    static let other = ProtocolContent(name: "Another example", steps: [ProtocolStep(name: "Step A"), ProtocolStep(name: "Step B")])
    static let longName = ProtocolContent(
        name: "An example with a much longer name than most, for the second plate", steps: [ProtocolStep(name: "Step A")])

    /// Pasted text with a timer, a speed and a time that could be read two ways.
    static let pasted = """
        Example to check
        1. Add 500 µL Buffer A and mix well.
        2. Keep on ice for 5 min.
        3. Spin at 1000 x g for 1 min.
        4. Warm to 37 °C for 10-15 min.
        5. Wash 3 x 5 min with Buffer B.
        """

    static func bottles(box: UUID, fridge: UUID) throws -> [Stock] {
        let day = CalendarDay(year: 2026, month: 11, day: 3)
        let names = ["Example 1", "Example 2", "Buffer A", "Sample 14", "Sample 15", "Long sample name 16", "Control"]
        let boxed = try names.enumerated().map { index, name in
            Stock(
                name: name, concentration: try LabelConcentration(Double(index + 1) * 25, .nanogramsPerMilliliter), location: box,
                spot: Well(row: index / 3, column: index % 4 + index / 4), made: day, initials: "SE")
        }
        return try boxed + [
            Stock(
                name: "Kanamycin", concentration: LabelConcentration(50, .milligramsPerMilliliter), note: "Blue lid",
                location: fridge, made: day, initials: "SE"),
            Stock(name: "Tris", concentration: LabelConcentration(1, .molar), location: fridge),
            Stock(name: "Buffer with a rather long name on its label", concentration: LabelConcentration(10, .fold)),
        ]
    }

    static let pipettes = [
        Pipette(name: "P20", smallest: Volume(2, .microliters), largest: Volume(20, .microliters), color: .yellow),
        Pipette(name: "P1000", smallest: Volume(100, .microliters), largest: Volume(1000, .microliters), color: .blue),
    ]

    static var looseNotes: [LogEntry] {
        [
            LogEntry(.note(Note("Order more tips")), at: .now.addingTimeInterval(-26 * 3600)),
            LogEntry(.note(Note("Is one wash enough?", tags: [.question])), at: .now.addingTimeInterval(-25 * 3600)),
            LogEntry(.note(Note("Book the microscope", tags: [.dayEnd])), at: .now.addingTimeInterval(-24 * 3600)),
        ]
    }

    static func dilution() throws -> LoggedCalculation {
        LoggedCalculation(
            try Dilution.stockVolume(
                stock: FoldConcentration(100, .fold), target: FoldConcentration(1, .fold), finalVolume: Volume(10, .milliliters)
            ).record, reagent: "Example")
    }

    static func pastSession(_ item: SavedProtocol) throws -> Session {
        let start = Date.now.addingTimeInterval(-28 * 3600)
        func at(_ minute: Double) -> Date { start.addingTimeInterval(minute * 60) }
        var session = Session(startedAt: start)
        try session.add(LogEntry(.calculation(dilution()), at: at(4)))
        try session.add(LogEntry(.timer(TimerEvent(timer: UUID(), name: "Heat block", kind: .started(minutes(10)))), at: at(9)))
        let step = item.content.steps[0]
        let done = RunStep(id: UUID(), step: step, planned: step, outcome: .done(at: at(20)))
        try session.add(
            LogEntry(.step(StepEvent(run: UUID(), protocolName: item.content.name, step: done, protocolID: item.id)), at: at(20)))
        try session.add(LogEntry(.note(Note("The second tube took longer to clear than the first one, so it had two more minutes.")), at: at(31)))
        try session.end(at: at(74))
        session.rename("Example session")
        return session
    }

    static func olderSession() throws -> Session {
        let start = Date.now.addingTimeInterval(-40 * 24 * 3600)
        var session = Session(startedAt: start)
        try session.add(LogEntry(.note(Note("Nothing to see")), at: start.addingTimeInterval(600)))
        try session.end(at: start.addingTimeInterval(3600))
        return session
    }

    /// Not a real recipe.
    static func recipe() throws -> Recipe {
        Recipe(
            name: "Example mix", volume: Volume(100, .milliliters),
            parts: [
                Recipe.Part(name: "Tris", amount: .concentration(try LabelConcentration(0.1, .molar))),
                Recipe.Part(name: "Powder B", amount: .mass(Mass(2, .grams))),
                Recipe.Part(name: "Buffer C", amount: .concentration(try LabelConcentration(1, .fold))),
                Recipe.Part(name: "Liquid D", amount: .volume(Volume(5, .milliliters))),
            ])
    }

    static func mix() -> MixSheet {
        var sheet = MixSheet()
        sheet.reagents = [
            .init(name: "Example mix, 2X", volume: "12.5"), .init(name: "Primer A", volume: "1.25"),
            .init(name: "Primer B", volume: "1.25"), .init(name: "Water", volume: "9"),
        ]
        (sheet.reactions, sheet.extra, sheet.isMixing) = ("10", "10", true)
        if case .done(let plan) = sheet.outcome(), let first = plan.rows.first { sheet.toggle(first) }
        return sheet
    }

    static func plate(_ stage: PlateSheet.Stage) throws -> PlateSheet {
        var sheet = PlateSheet(shape: GridShape(rows: 8, columns: 12))
        sheet.stage = stage
        sheet.map.name = "Example plate"
        sheet.map.addSamples("Control, Sample 14, Sample 15, Blank")
        sheet.map.volume = Volume(10, .microliters)
        guard stage != .setup else { return sheet }
        try sheet.map.layOut(copies: 3)
        if stage == .filling { for well in sheet.map.plan.prefix(5) { _ = sheet.tap(well) } }
        return sheet
    }

    @MainActor static func backup(_ name: String) throws -> Backup {
        var backup = Backup(app: BackupFixtures.version, made: .now.addingTimeInterval(-3 * 24 * 3600))
        for file in ItemFile.allCases {
            backup.items[file.rawValue] = try BackupFixtures.items(file, name).map { Backup.Row(id: $0.id, created: .now, data: $0.data) }
        }
        return backup
    }

    static var calendars: FakeCalendars {
        FakeCalendars(
            calendars: [
                CalendarInfo(id: "work", name: "Work", account: "Example account", accountID: "a"),
                CalendarInfo(id: "home", name: "Home", account: "Example account", accountID: "a"),
                CalendarInfo(id: "other", name: "Shared", account: "Another account", accountID: "b"),
            ],
            events: [
                .example("one", "Lab meeting", start: .now.addingTimeInterval(26 * 3600)),
                .example("two", "Seminar", start: .now.addingTimeInterval(50 * 3600)),
            ])
    }
}
