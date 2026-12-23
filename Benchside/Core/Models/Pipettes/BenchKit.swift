/// What the person said they have at the bench. Empty until they enter something, and an empty kit
/// has nothing to say.
struct BenchKit: Hashable, Sendable {
    var pipettes: [Pipette] = []
    var tubes: [Tube] = []

    /// Results are shown with four digits, so a smaller difference than that cannot be seen or set.
    private static let unseen = 5e-4

    static func isLess(_ a: Volume, _ b: Volume) -> Bool { a.baseValue < b.baseValue * (1 - unseen) }

    /// Every pipette whose range holds this volume, smallest first. Empty for anything that is not
    /// a volume to pipette.
    func pipettes(for item: RecordedItem) -> [Pipette] {
        guard item.field.isPipetted, case .volume(let volume) = item.value else { return [] }
        return pipettes.inOrder.filter { $0.takes(volume) }.reduce(into: []) { found, pipette in
            // Two that are just the same are one answer.
            if !found.contains(where: pipette.looksLike) { found.append(pipette) }
        }
    }
}

extension Field {
    /// True for a volume that goes into a tube in one go. A total or what is left in a well is only
    /// there to know.
    var isPipetted: Bool {
        switch self {
        case .stockVolume, .diluentVolume, .volume, .liquidVolume, .transferVolume, .componentVolume, .mixPerTube,
            .addedPerTube, .suspensionVolume, .mediumVolume, .dnaVolume, .bufferVolume, .enzymeVolume, .waterVolume: true
        default: false
        }
    }
}
