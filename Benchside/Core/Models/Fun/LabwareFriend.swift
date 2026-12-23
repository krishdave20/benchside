/// Who lives on Erlen's shelf. Each one comes out after something happened once, and stays. There is no
/// count and nothing to keep up, so there is never a reason to hurry a step.
///
/// The raw values are saved, so do not rename them.
enum LabwareFriend: String, CaseIterable, Identifiable, Sendable {
    case tube, pipette, timer, clipboard, centrifuge, plate, bottle

    var id: Self { self }

    /// Everyone who has a reason to come out. The tube is always there.
    static func outNow(entries: [LogEntry], hasEndedSession: Bool, hasStock: Bool) -> Set<LabwareFriend> {
        var out: Set<LabwareFriend> = [.tube]
        if hasEndedSession { out.insert(.centrifuge) }
        if hasStock { out.insert(.bottle) }
        for entry in entries {
            switch entry.content {
            case .calculation: out.insert(.pipette)
            case .timer: out.insert(.timer)
            case .step: out.insert(.clipboard)
            case .note: out.insert(.plate)
            case .reading: break
            }
        }
        return out
    }
}
