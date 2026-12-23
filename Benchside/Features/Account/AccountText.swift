import Foundation

/// Words for the account and for getting to know Erlen.
struct AccountText {
    /// The title of the row in Settings.
    func row(_ profile: Profile) -> String { Copy.text(profile.isAccount ? "account.title" : "account.create.row") }

    func field(_ field: LabField) -> String { Copy.text("field.\(field.rawValue)") }
    func work(_ work: BenchWork) -> String { Copy.text("work.\(work.rawValue)") }
    func experience(_ experience: ResearchExperience) -> String { Copy.text("experience.\(experience.rawValue)") }

    func extra(_ extra: AccountEraser.Extra, count: Int) -> String {
        Copy.text("account.extra.\(extra.rawValue)", String(count))
    }

    /// Says exactly what goes, so the last question can be answered without going back.
    func deleteQuestion(_ extras: [AccountEraser.Extra], count: (AccountEraser.Extra) -> Int) -> String {
        let also = extras.map { extra($0, count: count($0)) }
        guard !also.isEmpty else { return "\(Copy.text("account.delete.clears")) \(Copy.text("account.delete.keeps"))" }
        return "\(Copy.text("account.delete.clears")) \(Copy.text("account.delete.also", also.joined(separator: "; ")))"
    }
}
