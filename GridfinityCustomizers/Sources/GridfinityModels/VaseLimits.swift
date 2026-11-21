import GridfinityRebuilt

/// The ranges the vase model accepts. The customizer offers the same ranges. The build-time
/// benchmark in docs/superpowers/notes/2026-11-21-vase-build-times.md (release, M4 Max) keeps
/// every in-range download (build and 3MF export) under 5 s of native CPU time with these
/// limits, with about the same margin as the standard bin for the single-threaded browser: the
/// slowest, a 6x6 bin with an internal height of 72.8 mm at layer 0.1 with five compartments and
/// broken tabs (2984 slabs), takes 4.1 s end to end (0.6 s wall).
public struct VaseLimits: Sendable {
    /// Line width (`nozzle`) in mm. Above 1.0 the pinch's corner cut (line 248) and the inner
    /// wall (lines 398 to 407) no longer fit the wall.
    public static let nozzle = 0.25...1.0
    /// Layer height (`layer`) in mm; `validated()` also keeps it at most the line width.
    public static let layer = 0.1...0.6
    /// Bottom layers; `validated()` also keeps the floor, `layer * bottom_layer`, at most `maxFloor`.
    public static let bottomLayers = 0...10
    /// The thickest floor in mm, `h_base` (5 mm). The base's last cut (lines 196 to 197) removes
    /// everything from the top of its foot up to `h_base` above it, and the X cross is added after
    /// it. A thicker floor leaves the top of the base's shell and ribs above the cut's reach,
    /// floating over the cross (as in the original), so the layer height bounds the bottom layers:
    /// at layer 0.6 mm, at most 8.
    public static let maxFloor = Dimensions.standard.hBase
    /// The grid and the height do not set the build time on their own: a 6x6x12 bin with one
    /// compartment at layer 0.1 builds in about 1 s of CPU time.
    public static let gridSize = 1...6
    public static let unitsHeight = 2.0...12.0
    /// The internal and overall heights of the ends of `unitsHeight`: internal height is
    /// `7 * units - h_base - h_bot`, overall height `7 * units + 3.8` (the vase file's lip
    /// allowance). Internal height, and Overall height with the lip, cover the same bins as the
    /// units range (storage heights 9 to 79 mm). Without the lip the vase file subtracts no
    /// allowance, so Overall height gives storage heights of 12.8 to 82.8 mm, and up to 86 mm with
    /// the snap (87.8 rounds up to 91).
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
    /// The time per slab grows with the height and is highest at layer 0.1. Downloads (build and
    /// 3MF export, CPU time) of tall bins at layer 0.1 with broken tabs: 2984 slabs take 4.1 s,
    /// 3064 slabs 4.2 s and 3144 slabs (12 units, five compartments) 4.3 s. The cap leaves about
    /// 18 percent under 5 s; the other bins at the cap take 3.3 to 4.1 s.
    public static let maxSlabs = 3000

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
    /// unchanged. The layer height is also kept at most the line width, the floor at most
    /// `maxFloor` thick, and the compartments at most `compartmentsPerCell` per cell along X and at
    /// most `maxSlabs` divider slabs.
    func validated() -> VaseConfiguration {
        var c = self
        c.nozzle = clamp(c.nozzle, VaseLimits.nozzle)
        c.layer = min(clamp(c.layer, VaseLimits.layer), c.nozzle)
        c.bottomLayers = clamp(c.bottomLayers, VaseLimits.bottomLayers)
        while c.bottomLayers > 1, c.layer * Double(c.bottomLayers) > VaseLimits.maxFloor {
            c.bottomLayers -= 1
        }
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
