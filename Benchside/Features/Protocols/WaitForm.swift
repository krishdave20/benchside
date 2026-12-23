import Foundation

/// One timer while it is being typed.
struct WaitForm: Hashable {
    var time = ""
    var unit = TimeSpan.Unit.minutes
    var count = 1

    init() {}

    init(_ wait: StepWait, locale: Locale = .autoupdatingCurrent) {
        let form = StepForm(ProtocolStep(name: "", timer: .single(wait.time)), locale: locale)
        (time, unit, count) = (form.time, form.timeUnit, wait.count)
    }

    /// Nil if the number can't be read.
    func wait(locale: Locale = .autoupdatingCurrent) -> StepWait? {
        guard let number = NumberEntry.read(time, locale: locale), number > 0, number.isFinite else { return nil }
        return StepWait(time: TimeSpan(number, unit), count: count)
    }
}
