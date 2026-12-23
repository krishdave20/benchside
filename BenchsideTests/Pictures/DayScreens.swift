import SwiftUI

@testable import Benchside

/// Plan my day on different days. They are built around the time the picture is taken.
extension PictureScreen {
    static let planning: [PictureScreen] = [
        PictureScreen(name: "day-empty", filling: .empty) { _ in Pushed { DayPlanView() } },
        PictureScreen(name: "day-offers") { _ in Pushed { DayPlanView() } },
        PictureScreen(name: "day-normal") { world in
            try fill(world)
            let run = try world.dayBook.start(world.example.id)
            if let run { try world.desk.next(run) }
            return Pushed { DayPlanView() }
        },
        PictureScreen(name: "day-overfull") { world in
            _ = world.dayBook.add(world.dayBook.read("Clean the freezer 5 h\nEmail Sam 20 min\nWrite the report 4 h\nCall about the order").entries)
            world.dayBook.change { $0.leave = min(23, hour(world) + 3) * 60 }
            return Pushed { DayPlanView() }
        },
        PictureScreen(name: "day-added") { world in
            let added = world.dayBook.add(world.dayBook.read("exam\nEmail Sam 20 min\nexample\nLabel plates after email\nPour plates at 0:05").entries)
            return Pushed { DayPlanView(added: added.added) }
        },
        PictureScreen(name: "day-late") { world in
            try fill(world)
            _ = try world.dayBook.start(world.example.id)
            world.dayBook.change { plan in
                _ = plan.tasks.map { tasks in plan.expected = [tasks[0].id: .now.addingTimeInterval(-1500)] }
            }
            return Pushed { DayPlanView() }
        },
        PictureScreen(name: "day-options") { world in
            try fill(world)
            return DaySheetView(sheet: .options, offer: .constant(nil))
        },
        PictureScreen(name: "day-edit") { world in
            let added = world.dayBook.add(world.dayBook.read("Email Sam").entries).added
            return DaySheetView(sheet: .edit(added.first?.id ?? world.example.id), offer: .constant(nil))
        },
        PictureScreen(name: "day-times") { world in
            world.dayBook.change { $0.toggle(world.example.id) }
            return StepTimesView(id: world.example.id)
        },
    ]

    @MainActor private static func hour(_ world: PictureWorld) -> Int { Calendar.current.component(.hour, from: .now) }

    /// Two protocols, one with a wait nobody has timed, a task, a meeting, lunch and a reminder.
    @MainActor private static func fill(_ world: PictureWorld) throws {
        let long = try world.protocols.add(ProtocolContent(name: "Long example", steps: [
            ProtocolStep(name: "Mix the parts"), ProtocolStep(name: "Program", timer: .single(TimeSpan(50, .minutes))),
            ProtocolStep(name: "Move to a new tube"), ProtocolStep(name: "Let it set"), ProtocolStep(name: "Put it away"),
        ]))
        world.dayBook.change { plan in
            plan.toggle(world.example.id)
            plan.toggle(long)
            plan.lunch = .init(start: min(22, hour(world) + 2) * 60, minutes: 30)
            plan.leave = min(23, hour(world) + 6) * 60
        }
        _ = world.dayBook.add(world.dayBook.read("Email Sam 20 min").entries)
        world.reminders.restore(PlannedReminder(words: "Take the plates out", at: .now.addingTimeInterval(80 * 60)))
        let start = Calendar.current.startOfDay(for: .now).addingTimeInterval(Double(hour(world) + 3) * 3600)
        let meeting = PlanMeeting(id: "a", title: "Example meeting", start: start, end: start.addingTimeInterval(3600))
        world.dayBook.sources.meetings = { [meeting] }
    }
}
