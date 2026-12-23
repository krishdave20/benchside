import Foundation

/// Suggests when to get things ready: ice, a heat block, something to thaw.
///
/// It works from the plan, the step that needs the thing, and how early the person asked to be told.
/// That lead time is their own setting. Nothing here knows how long any equipment takes.
///
/// Times are whole seconds after the start of the plan, as in `DayPlanner`.
enum PrepPlanner {
    struct Need: Identifiable, Hashable, Sendable {
        /// The protocol it is for.
        let job: UUID
        let ahead: ReadyAhead
        /// The step that needs it, counted from 1 as the person sees it.
        let number: Int
        /// When that step runs. Nil if nobody can say.
        let step: Range<Int>?
        let lead: Int
        /// The last step before it that has no time, if that is why. It is said when that one starts.
        var after: Untimed?
        /// The person picked this time.
        var moved: Int?

        var id: String { Self.id(job, ahead) }
        static func id(_ job: UUID, _ ahead: ReadyAhead) -> String { "\(job.uuidString)|\(ahead.id)" }
    }

    struct Untimed: Hashable, Sendable {
        let name: String
        /// It is the step in hand, so the time to get ready is now.
        let isInHand: Bool
    }

    /// What keeps someone from getting things ready.
    enum Obstacle: Hashable, Sendable {
        /// Hands-on work, by the name of the step.
        case work(String)
        case meeting(String)
        case lunch
    }

    struct Busy: Hashable, Sendable {
        let range: Range<Int>
        let what: Obstacle
    }

    /// No good moment, so the person chooses.
    struct Clash: Hashable, Sendable {
        let what: Obstacle
        /// Before it begins. Nil if it has begun already.
        let before: Int?
        /// In the middle of it, at the time they asked for.
        let during: Int
        let after: Int
    }

    struct Item: Identifiable, Hashable, Sendable {
        let need: Need
        fileprivate(set) var at: Int
        /// Seconds between then and the step.
        var leaves: Int { max(0, (need.step?.lowerBound ?? at) - at) }
        var isShort: Bool { leaves < need.lead }
        /// Sooner than asked for, because hands are busy at that moment.
        fileprivate(set) var isEarly = false
        var clash: Clash?
        var id: String { need.id }
    }

    /// One piece of equipment wanted at two temperatures at once.
    struct Rivals: Hashable, Sendable {
        let first: Need
        let second: Need
    }

    struct Plan: Hashable, Sendable {
        /// In order of time. Things in one group can be done in one go.
        var groups: [[Item]] = []
        /// No clock time is known for these.
        var untimed: [Need] = []
        var rivals: [Rivals] = []
        var isEmpty: Bool { groups.isEmpty && untimed.isEmpty }
    }

    /// Moving something further forward than this is the person's choice to make.
    private static let mostEarly = 15 * 60
    /// Things this close together are done in one go, at the earlier time.
    private static let together = 10 * 60

    static func plan(_ needs: [Need], around busy: [Busy]) -> Plan {
        var plan = Plan()
        plan.untimed = needs.filter { $0.step == nil }
        let items = needs.filter { $0.step != nil }.map { place($0, around: busy) }.sorted { $0.at < $1.at }
        for item in items {
            if let first = plan.groups.last?.first, canJoin(item, first) {
                var item = item
                item.isEarly = false
                item.at = first.at
                plan.groups[plan.groups.count - 1].append(item)
            } else {
                plan.groups.append([item])
            }
        }
        plan.rivals = rivals(plan.groups.flatMap(\.self))
        return plan
    }

    private static func canJoin(_ item: Item, _ first: Item) -> Bool {
        item.clash == nil && first.clash == nil && item.need.moved == nil && first.need.moved == nil
            && item.at - first.at <= together
    }

    private static func place(_ need: Need, around busy: [Busy]) -> Item {
        if let moved = need.moved { return Item(need: need, at: max(0, moved)) }
        // The last moment that still gives the time they asked for. If that has passed, now is best.
        let latest = max(0, (need.step?.lowerBound ?? 0) - need.lead)
        guard let hit = busy.first(where: { $0.range.contains(latest) && ($0.range.lowerBound < latest || latest == 0) }) else {
            return Item(need: need, at: latest)
        }
        // Work that follows on without a break counts as one stretch.
        var (from, to) = (hit.range.lowerBound, hit.range.upperBound)
        while let earlier = busy.first(where: { $0.range.lowerBound < from && $0.range.upperBound >= from }) { from = earlier.range.lowerBound }
        while let later = busy.first(where: { $0.range.upperBound > to && $0.range.lowerBound <= to }) { to = later.range.upperBound }
        // Something that begins at the very start of the plan has begun already.
        if from > 0, latest - from <= mostEarly { return Item(need: need, at: from, isEarly: true) }
        let clash = Clash(what: hit.what, before: from > 0 ? from : nil, during: latest, after: to)
        return Item(need: need, at: from > 0 ? from : latest, isEarly: from > 0, clash: clash)
    }

    private static func rivals(_ items: [Item]) -> [Rivals] {
        var found: [Rivals] = []
        for (index, first) in items.enumerated() {
            for second in items[(index + 1)...] where areRivals(first, second) {
                found.append(Rivals(first: first.need, second: second.need))
            }
        }
        return found
    }

    private static func areRivals(_ first: Item, _ second: Item) -> Bool {
        let (one, two) = (first.need.ahead, second.need.ahead)
        guard let thing = one.preparation.thing, thing.lowercased() == two.preparation.thing?.lowercased(),
            let cold = one.preparation.temperature(of: one.step), let warm = two.preparation.temperature(of: two.step), cold != warm,
            let firstEnd = first.need.step?.upperBound, let secondEnd = second.need.step?.upperBound
        else { return false }
        return first.at < secondEnd && second.at < firstEnd
    }
}
