import GridfinityRebuilt

/// The ranges the vase model accepts. The customizer offers the same ranges. The build-time
/// benchmark in docs/superpowers/notes/2026-11-21-vase-build-times.md (release, M4 Max) keeps
/// every in-range bin under 5 s of native CPU time with these limits, with about the same margin
/// as the standard bin for the single-threaded browser: the slowest, 6x6x12 at layer 0.1 with
/// five compartments and broken tabs (3144 slabs), takes 4.2 s (0.49 s wall).
public struct VaseLimits: Sendable {
    /// Line width (`nozzle`) in mm. Above 1.0 the pinch's corner cut (line 248) and the inner
    /// wall (lines 398 to 407) no longer fit the wall.
    public static let nozzle = 0.25...1.0
    /// Layer height (`layer`) in mm; `validated()` also keeps it at most the line width.
    public static let layer = 0.1...0.6
    public static let bottomLayers = 0...10
    /// The grid and the height do not set the build time on their own: a 6x6x12 bin with one
    /// compartment at layer 0.1 builds in about 1 s of CPU time.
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
    /// The most divider slabs a bin may have: `slabIndices.count * (compartments - 1)`, one
    /// layer-tall box per layer and divider. The build time follows this count, so tall bins with
    /// thin layers allow fewer compartments; `validated()` lowers the compartments to stay under it.
    /// The time per slab grows with the height. At 12 units with broken tabs, 3144 slabs take
    /// 4.2 s of CPU time, 3930 slabs 4.75 s, 4488 slabs 5.0 s and 4716 slabs 5.3 s; twelve
    /// compartments at layer 0.1 (8646 slabs) take 8.3 s. The cap leaves about 14 to 16 percent
    /// under 5 s; shorter bins at the cap take 3.7 to 4.0 s.
    public static let maxSlabs = 3500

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
    /// most `compartmentsPerCell` per cell along X and at most `maxSlabs` divider slabs.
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
        while c.compartments > 1,
              VaseGeometry(c).slabIndices.count * (c.compartments - 1) > VaseLimits.maxSlabs {
            c.compartments -= 1
        }
        return c
    }
}
