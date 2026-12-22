/// When to warn that a volume is too small to pipette well.
///
/// The default of 1 µL is this app's choice, not a published limit. It depends on the
/// pipette, so it is a setting.
struct PipettingSettings: Hashable, Codable, Sendable {
    var smallestVolume: Volume

    static let appDefault = PipettingSettings(smallestVolume: Volume(1, .microliters))

    /// One warning per volume under the threshold. Zero is fine, since nothing is pipetted.
    func warnings(for volumes: [(field: Field, name: String?, volume: Volume)]) -> [CalculationWarning] {
        volumes
            .filter { $0.volume.baseValue > 0 && $0.volume.baseValue < smallestVolume.baseValue * (1 - 1e-9) }
            .map { .smallVolume($0.field, name: $0.name, volume: $0.volume, threshold: smallestVolume) }
    }

    func warnings(for field: Field, _ volume: Volume) -> [CalculationWarning] {
        warnings(for: [(field, nil, volume)])
    }
}

/// Something to point out. The result is still correct.
enum CalculationWarning: Hashable, Codable, Sendable {
    case smallVolume(Field, name: String?, volume: Volume, threshold: Volume)
    /// The input is outside the range the model was fitted to.
    case outsideModelRange(Field)
}
