import Cadova
import GridfinityRebuilt

/// The ranges the lite bin page offers. `validated()` keeps every configuration inside them. The
/// maxima come from the build-time benchmark in docs/superpowers/notes/2026-11-21-lite-build-times.md
/// (release build, CPU time as the guide to a single-threaded browser build; the rule is under 5 s
/// of native CPU time for every configuration in range, at most 4.3 s for the slowest).
///
/// An OpenSCAD sweep of the ranges' corners on the patched copy of gridfinity-rebuilt-lite.scad
/// (404 configurations: 1 to 4 compartments per cell on both axes under every tab style, half
/// cells, every lip style at the lowest height of every height style, the thinnest and thickest
/// floor against every hole style, only corners and base division 2) gives one shell in every
/// case: no closed pocket and no loose piece.
public struct LiteLimits: Sendable {
    /// Grid cells per axis, in steps of half a cell. 6 x 6 (252 mm) is about the largest common bed.
    public static let gridSize = 0.5...6.0
    public static let gridStep = 0.5
    /// As the standard bin: a 1 unit bin has a 2 mm storage height under the 2.2 mm floor, so its
    /// cutters are inverted; the shortest bin is 2 units (9 mm). The millimeter ranges give the same
    /// storage heights, 9 to 79 mm with the regular lip.
    public static let unitsHeight = 2.0...12.0
    public static let internalHeight = 6.8...76.8
    public static let externalHeight = 14.0...84.0

    /// The range of `gridZ` in the given height mode.
    public static func heightRange(for mode: HeightMode) -> ClosedRange<Double> {
        switch mode {
        case .units: unitsHeight
        case .internalMillimeters: internalHeight
        case .externalMillimeters: externalHeight
        }
    }

    /// Compartments per axis (divx, divy), at least 1 (Q8) and at most `compartmentsPerCell` per
    /// grid cell (Q28: 5 x 5 in one cell leaves closed pockets). The lite file has no scoop, so a
    /// tab across the compartment closes no pocket at any count up to 4 per cell (Q35): there is no
    /// lower cap along Y.
    public static let compartments = 1...8
    public static let compartmentsPerCell = 4
    /// The floor under the hollow (bottom_layer), in mm. Under 0.3935 mm the shrunken foot's own
    /// bottom is the floor, and from 5.25 mm the hollow starts at the slab and part B refills it
    /// (Q32), so every value in this range changes the part.
    public static let bottomThickness = 0.4...5.0
    public static let bottomThicknessStep = 0.1
    /// The largest base division (feet per grid cell per axis); the page offers Auto, 1 and 2.
    public static let baseDivision = BaseDivision.two
}

private func clamp<T: Comparable>(_ value: T, _ range: ClosedRange<T>) -> T {
    min(max(value, range.lowerBound), range.upperBound)
}

public extension LiteConfiguration {
    /// A copy with every value inside `LiteLimits`. In-range input is returned unchanged.
    ///
    /// Grid sizes are rounded to half cells. The height is clamped to its mode's range; with the
    /// lip removed in the overall-height mode the original subtracts the lip (Q2), so the minimum is
    /// raised by `h_lip` and every bin keeps a storage height of at least 9 mm. Compartments are at
    /// least 1 (Q8) and at most four per grid cell (Q28). The bottom thickness is clamped to
    /// 0.4...5 (Q32). Only corners is kept only with a hole style (Q22). A base division above
    /// `LiteLimits.baseDivision` is lowered to it.
    func validated() -> LiteConfiguration {
        var c = self
        let step = LiteLimits.gridStep
        c.gridX = (clamp(c.gridX, LiteLimits.gridSize) / step).rounded() * step
        c.gridY = (clamp(c.gridY, LiteLimits.gridSize) / step).rounded() * step

        var heights = LiteLimits.heightRange(for: c.heightMode)
        if c.heightMode == .externalMillimeters && c.lipStyle == .removed {
            let lowest = heights.lowerBound + Dimensions.standard.hLip
            heights = lowest...max(lowest, heights.upperBound)
        }
        c.gridZ = clamp(c.gridZ, heights)

        c.compartmentsX = clamp(c.compartmentsX, Self.compartmentRange(cells: c.gridX))
        c.compartmentsY = clamp(c.compartmentsY, Self.compartmentRange(cells: c.gridY))
        c.bottomThickness = clamp(c.bottomThickness, LiteLimits.bottomThickness)

        if c.baseDivisionX.rawValue > LiteLimits.baseDivision.rawValue { c.baseDivisionX = LiteLimits.baseDivision }
        if c.baseDivisionY.rawValue > LiteLimits.baseDivision.rawValue { c.baseDivisionY = LiteLimits.baseDivision }

        if c.holeStyle == .none { c.onlyCorners = false }
        return c
    }

    /// `cells` is already clamped, so the per-cell count is at least 2 and the `max(1, ...)` guard
    /// keeps the range valid only if the grid minimum drops under a quarter cell.
    private static func compartmentRange(cells: Double) -> ClosedRange<Int> {
        let perCells = max(1, Int((Double(LiteLimits.compartmentsPerCell) * cells).rounded(.down)))
        return LiteLimits.compartments.lowerBound...min(LiteLimits.compartments.upperBound, perCells)
    }
}

/// The plain values the lite bin page collects. The defaults are gridfinity-rebuilt-lite.scad's.
public struct LiteInput: Sendable, Equatable {
    /// The single source of the page's default values.
    public static let defaults = LiteInput()

    public var gridX = 3.0
    public var gridY = 3.0
    public var heightStyle: BinHeightStyle = .sevenMillimeterUnits
    public var unitsHeight = 6.0
    /// 34.8 mm inside and 42 mm overall are the same bin as 6 units.
    public var internalHeight = 34.8
    public var externalHeight = 42.0
    public var snapHeight = false
    public var lipStyle: BinLipStyle = .regular
    public var compartmentsX = 2
    public var compartmentsY = 2
    public var tabStyle: TabStyle = .auto
    public var holeStyle: LiteHoleStyle = .none
    public var onlyCorners = false
    public var baseDivisionX: BinBaseDivision = .auto
    public var baseDivisionY: BinBaseDivision = .auto
    public var bottomThickness = 1.0
    /// The color of the part (OpenSCAD's tomato). It does not change the geometry.
    public var color = Color(hex: "#FF6347")

    public init() {}

    /// The validated configuration, with the height from the field that matches `heightStyle`.
    public var configuration: LiteConfiguration {
        var c = LiteConfiguration()
        c.gridX = gridX
        c.gridY = gridY
        switch heightStyle {
        case .sevenMillimeterUnits: c.gridZ = unitsHeight
        case .internalHeight: c.gridZ = internalHeight
        case .externalHeight: c.gridZ = externalHeight
        }
        c.heightMode = heightStyle.mode
        c.snapHeight = snapHeight
        c.lipStyle = lipStyle.lipStyle
        c.compartmentsX = compartmentsX
        c.compartmentsY = compartmentsY
        c.tabStyle = tabStyle
        c.holeStyle = holeStyle
        c.onlyCorners = onlyCorners
        c.baseDivisionX = baseDivisionX.division
        c.baseDivisionY = baseDivisionY.division
        c.bottomThickness = bottomThickness
        return c.validated()
    }
}

extension LiteHoleStyle: ParameterChoice {
    public var displayName: String {
        switch self {
        case .none: "None"
        case .magnet: "Magnet"
        case .magnetAndScrew: "Magnet and screw"
        case .magnetAndScrewSlit: "Magnet and screw (printable slit)"
        }
    }
}
