import Cadova
import GridfinityRebuilt

/// The ranges the lite bin page offers. `validated()` keeps every configuration inside them. The
/// maxima come from the build-time benchmark in docs/superpowers/notes/2026-11-21-lite-build-times.md
/// (release build, CPU time as the guide to a single-threaded browser build). The rule is under
/// 5 s of native CPU time for every configuration in range, and it is provisional: native CPU
/// time stands in for the browser, which is not yet timed. The slowest in range, 3.5 x 3.5 x 12
/// with 4 x 4 compartments, slit holes and a 5 mm floor, takes 4.4 to 4.7 s CPU to build and 4.8
/// to 4.9 s to download (0.6 s wall) on a quiet machine, and up to 5.3 s under load.
///
/// Every configuration in range is one piece. Center tabs on compartments over 53.2 mm wide
/// leave loose tabs and divider slivers in shallow compartments, in the original too, so
/// `validated()` keeps such compartments at least `LiteDesign.centerTabMinimumDepth` deep (Q35).
/// The page's output was swept for loose pieces and closed pockets over every tab style and lip
/// style, heights 2 to 12 units and overall heights 14 to 84 mm, and every compartment count
/// along Y on grids half a cell to two cells deep, with compartments over 53.2 mm wide and narrow
/// ones (docs/superpowers/notes/2026-11-21-lite-build-times.md, "Loose pieces").
public struct LiteLimits: Sendable {
    /// Grid cells per axis, in steps of half a cell. The size is limited by time: each foot is built
    /// twice (the base and the shrunken core), so the cost follows the number of feet, and a half
    /// cell grid has two feet per cell along that axis. 3.5 x 3.5 (49 feet) is the slowest size in
    /// range; 4.5 x 4.5 (81 feet) with 4 x 4 compartments, slit holes and a 5 mm floor takes 6.9 s
    /// CPU to download.
    public static let gridSize = 0.5...4.0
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
    /// tab across the compartment closes no pocket (Q35). Center tabs narrower than the compartment
    /// need compartments at least `LiteDesign.centerTabMinimumDepth` (18.7 mm) deep when there is
    /// more than one row, which allows 2 per cell along Y (Q35). The maximum is limited by time:
    /// the bin and the tall bin each build the filleted cutters: 8 x 8 takes over 5 s CPU on every
    /// grid from 2.5 x 2.5 up (5.2 s on 3 x 3), and 5 x 5 on the slowest grid 5.3 s to download.
    public static let compartments = 1...4
    public static let compartmentsPerCell = 4
    /// The floor under the hollow (bottom_layer), in mm. Under 0.3935 mm the shrunken foot's own
    /// bottom is the floor, and from 5.25 mm the hollow starts at the slab and part B refills it
    /// (Q32), so every value in this range changes the part.
    public static let bottomThickness = 0.4...5.0
    public static let bottomThicknessStep = 0.1
    /// The largest base division (feet per grid cell per axis); the page offers Auto and 1
    /// (`LiteBaseDivision`). Base division 2 quadruples the feet, which are built twice: 4 x 4 with
    /// 4 x 4 compartments, slit holes and a 5 mm floor takes 5.5 s CPU to download. Half cell grids
    /// still have two feet per cell along the half cell axis with Auto, as in the original.
    public static let baseDivision = BaseDivision.one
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
    /// least 1 (Q8) and at most four per grid cell (Q28), and fewer along Y where center tabs would
    /// leave loose pieces (Q35, `LiteDesign.centerTabsLeaveLoosePieces`). The bottom thickness is
    /// clamped to 0.4...5 (Q32). Only corners is kept only with a hole style (Q22). A base division
    /// above `LiteLimits.baseDivision` is lowered to it.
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
        // Q35: center tabs on shallow compartments leave loose pieces
        while c.compartmentsY > 1 && LiteDesign(c).centerTabsLeaveLoosePieces { c.compartmentsY -= 1 }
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
    public var baseDivisionX: LiteBaseDivision = .auto
    public var baseDivisionY: LiteBaseDivision = .auto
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

/// The page's base division (`div_base_x`, `div_base_y`): the choices of `BaseDivision` up to
/// `LiteLimits.baseDivision`, raw value for raw value the same.
public enum LiteBaseDivision: Int, CaseIterable, Sendable {
    case auto = 0, one

    public var division: BaseDivision {
        switch self {
        case .auto: .auto
        case .one: .one
        }
    }
}

extension LiteBaseDivision: ParameterChoice {
    public var displayName: String {
        switch self {
        case .auto: "Auto"
        case .one: "1"
        }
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
