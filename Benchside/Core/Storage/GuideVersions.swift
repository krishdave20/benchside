import Foundation

/// The person's own versions of what is in the guide.
extension ItemKeeper where Item == SavedProtocol {
    /// Only ever a protocol that the person linked, or added from the guide.
    func version(of entry: GuideEntry) -> SavedProtocol? { items.byName.first { $0.guide?.entry == entry.id } }

    /// Protocols with the same name that are not linked to anything. A name proves nothing, so these
    /// are offered and never linked by themselves.
    func sameName(as entry: GuideEntry) -> [SavedProtocol] {
        items.byName.filter {
            $0.guide == nil && $0.content.name.trimmed.compare(
                entry.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }

    /// Not a new version of the protocol, since what it says stays the same.
    func link(_ id: UUID, to entry: GuideEntry, source: String? = nil) {
        guard var item = self[id] else { return }
        item.guide = GuideLink(entry: entry.id, fields: entry.fields, source: (source ?? entry.sources.joined(separator: "\n")).trimmed)
        put(item)
    }

    /// Gives back the link, so that it can be put back.
    @discardableResult func unlink(_ id: UUID) -> GuideLink? {
        guard var item = self[id], let link = item.guide else { return nil }
        item.guide = nil
        put(item)
        return link
    }

    func relink(_ id: UUID, _ link: GuideLink) {
        guard var item = self[id] else { return }
        item.guide = link
        put(item)
    }
}
