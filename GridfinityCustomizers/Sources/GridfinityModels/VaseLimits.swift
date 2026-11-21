import GridfinityRebuilt

/// The ranges the vase model accepts. The customizer offers the same ranges. The maxima come
/// from the build-time benchmark in docs/superpowers/notes/2026-11-vase-build-times.md.
public struct VaseLimits: Sendable {
    /// Line width (`nozzle`) in mm. Above 1.0 the pinch's corner cut (line 248) and the inner
    /// wall (lines 398 to 407) no longer fit the wall.
    public static let nozzle = 0.25...1.0
    /// Layer height (`layer`) in mm; `validated()` also keeps it at most the line width.
    public static let layer = 0.1...0.6
    public static let bottomLayers = 0...10
    public static let gridSize = 1...6
    public static let unitsHeight = 2.0...12.0
    /// The internal and overall heights of the same bins as `unitsHeight`: internal height is
    /// `7 * units - h_base - h_bot`, overall height `7 * units + 3.8` (the vase file's lip allowance).
    public static let internalHeight = (unitsHeight.lowerBound * 7 - baseAndFloor)...(unitsHeight.upperBound * 7 - baseAndFloor)
    public static let externalHeight = (unitsHeight.lowerBound * 7 + lipAllowance)...(unitsHeight.upperBound * 7 + lipAllowance)
    /// `h_base + h_bot`, 7.2 mm.
    static let baseAndFloor = Dimensions.standard.hBase + Dimensions.standard.hBot
    /// The vase file's lip allowance, 3.8 mm (Q14).
    static let lipAllowance = VaseConfiguration().lipHeightAllowance
    public static let compartments = 1...12
    /// At most three compartments per cell: with four, a broken tab's cutter has no length left.
    public static let compartmentsPerCell = 3
    public static let tabAngle = 30.0...50.0

    static func height(for mode: HeightMode) -> ClosedRange<Double> {
        switch mode {
        case .units: unitsHeight
        case .internalMillimeters: internalHeight
        case .externalMillimeters: externalHeight
        }
    }
}

private func clamp<T: Comparable>(_ value: T, _ range: ClosedRange<T>) -> T {
    min(max(value, range.lowerBound), range.upperBound)
}

public extension VaseConfiguration {
    /// A copy with every value clamped to what the model supports. In-range input is returned
    /// unchanged. The layer height is also kept at most the line width, and the compartments at
    /// most `compartmentsPerCell` per cell along X.
    func validated() -> VaseConfiguration {
        var c = self
        c.nozzle = clamp(c.nozzle, VaseLimits.nozzle)
        c.layer = min(clamp(c.layer, VaseLimits.layer), c.nozzle)
        c.bottomLayers = clamp(c.bottomLayers, VaseLimits.bottomLayers)
        c.gridX = clamp(c.gridX, VaseLimits.gridSize)
        c.gridY = clamp(c.gridY, VaseLimits.gridSize)
        c.gridZ = clamp(c.gridZ, VaseLimits.height(for: c.heightMode))
        c.compartments = clamp(c.compartments, 1...min(VaseLimits.compartments.upperBound, VaseLimits.compartmentsPerCell * c.gridX))
        c.tabAngle = clamp(c.tabAngle, VaseLimits.tabAngle)
        return c
    }
}
