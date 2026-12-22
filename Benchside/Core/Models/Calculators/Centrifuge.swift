import Foundation

/// Relative centrifugal force from first principles. The usual shortcut,
/// 1.118 × 10⁻⁵ × r(cm) × rpm², is the same formula with rounded constants.
enum Centrifuge {
    /// Standard gravity in m/s². Exact by definition (BIPM, The International System of Units).
    private static let standardGravity = 9.80665

    static func force(speed: RotationalSpeed, radius: Length) throws -> Calculation<CentrifugalForce> {
        try Check.positive(speed, .speed)
        try Check.positive(radius, .rotorRadius)
        let radiansPerSecond = speed.value(in: .rpm) * 2 * .pi / 60
        let force = CentrifugalForce(
            radiansPerSecond * radiansPerSecond * radius.value(in: .meters) / standardGravity, .timesGravity)
        return try Calculation(
            .centrifuge, output: force,
            inputs: [RecordedItem(.speed, speed), RecordedItem(.rotorRadius, radius)],
            formula: Formula.forceFromSpeed, results: [RecordedItem(.force, force)])
    }

    static func speed(force: CentrifugalForce, radius: Length) throws -> Calculation<RotationalSpeed> {
        try Check.positive(force, .force)
        try Check.positive(radius, .rotorRadius)
        let radiansPerSecond =
            (force.value(in: .timesGravity) * standardGravity / radius.value(in: .meters)).squareRoot()
        let speed = RotationalSpeed(radiansPerSecond * 60 / (2 * .pi), .rpm)
        return try Calculation(
            .centrifuge, output: speed,
            inputs: [RecordedItem(.force, force), RecordedItem(.rotorRadius, radius)],
            formula: Formula.speedFromForce, results: [RecordedItem(.speed, speed)])
    }
}
