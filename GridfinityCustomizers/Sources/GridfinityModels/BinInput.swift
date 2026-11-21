import Cadova
import GridfinityRebuilt

/// The ranges the bin page offers. `validated()` keeps every configuration inside them. The maxima
/// come from the build-time benchmark in docs/superpowers/notes/2026-11-21-bin-build-times.md
/// (release build, Apple M4 Max, CPU time as the guide to a single-threaded browser build; the rule
/// is under 5 s of native CPU time for every configuration in range).
public struct BinLimits: Sendable {
    /// Grid cells per axis, in steps of half a cell. 6 x 6 (252 mm) is about the largest common bed.
    /// The size is not limited by time: 6.5 x 6.5 with the slowest interior takes 4.6 s CPU.
    public static let gridSize = 0.5...6.0
    public static let gridStep = 0.5
    /// A 1 unit bin has a 2 mm storage height, under the 2.2 mm floor, so its cutters are inverted.
    /// The shortest bin is 2 units (storage height 9 mm). The height hardly changes the build time
    /// (13 units takes 4.2 s CPU in the slowest case, 12 units 4.3 s), so 12 units (84 mm) is a
    /// size choice, not a time limit.
    public static let unitsHeight = 2.0...12.0
    /// The millimeter ranges give the same storage heights, 9 to 79 mm: internal = storage - 2.2,
    /// overall (to the wall top, without the lip) = storage + 5.
    public static let internalHeight = 6.8...76.8
    public static let externalHeight = 14.0...84.0
    public static let minimumStorageHeight = 9.0

    /// The range of `gridZ` in the given height mode.
    public static func heightRange(for mode: HeightMode) -> ClosedRange<Double> {
        switch mode {
        case .units: unitsHeight
        case .internalMillimeters: internalHeight
        case .externalMillimeters: externalHeight
        }
    }

    /// Compartments per axis (divx, divy); at most `compartmentsPerCell` per grid cell (Q28).
    /// The slowest bin in range, 6x6x12 with 8 x 8 compartments without tabs and base division 2,
    /// takes 4.3 s CPU (0.38 s wall); 9 x 9 takes 4.7 s and 10 x 10 5.2 s. 8 keeps a margin for
    /// the browser, which builds on one thread and slower than native.
    public static let compartments = 1...8
    public static let compartmentsPerCell = 4
    public static let scoop = 0.0...1.0
    /// Cylinders per axis (cdivx, cdivy). 12 x 12 on a 6x6x12 bin with base division 2 takes at
    /// most 3.5 s CPU (along Y); 13 x 13 takes 2.6 s (vertical), so the count is not time-bound.
    public static let cylinders = 1...12
    public static let cylinderDiameter = 1.0...40.0
    public static let cylinderHeight = 0.5...80.0
    public static let cylinderDepth = 0.0...80.0
    /// The page's control; validated() also keeps it under the storage height.
    public static let internalBlockHeight = 0.0...80.0
    /// The largest base division (feet per grid cell per axis). Every foot is a separate solid:
    /// a 6x6 bin with base division 4 (576 feet) takes 4.4 s CPU solid and 10.1 s with 12 x 12
    /// compartments, and base division 3 (324 feet) still takes 5.9 s with 8 x 8 compartments.
    /// Base division 2 (144 feet) is in the 4.3 s case above, so the page offers Auto, 1 and 2.
    public static let baseDivision = BaseDivision.two
}

private func clamp<T: Comparable>(_ value: T, _ range: ClosedRange<T>) -> T {
    min(max(value, range.lowerBound), range.upperBound)
}

public extension BinConfiguration {
    /// A copy with every value inside `BinLimits`. In-range input is returned unchanged.
    ///
    /// Grid sizes are rounded to half cells. The height is clamped to its mode's range; with the
    /// lip removed in the overall-height mode the original subtracts the lip (Q2), so the minimum
    /// is raised by `h_lip` and every bin keeps a storage height of at least 9 mm. Compartments are
    /// limited to four per grid cell (Q28), the scoop to 0...1 (Q19). The internal block height
    /// applies only to a solid bin (Q3) and stays under its storage height. Only corners is kept
    /// only for hole styles 1 to 3 (Q6, Q22). A base division above `BinLimits.baseDivision` is
    /// lowered to it.
    func validated() -> BinConfiguration {
        var c = self
        let step = BinLimits.gridStep
        c.gridX = (clamp(c.gridX, BinLimits.gridSize) / step).rounded() * step
        c.gridY = (clamp(c.gridY, BinLimits.gridSize) / step).rounded() * step

        var heights = BinLimits.heightRange(for: c.heightMode)
        if c.heightMode == .externalMillimeters && c.lipStyle == .removed {
            let lowest = heights.lowerBound + Dimensions.standard.hLip
            heights = lowest...max(lowest, heights.upperBound)
        }
        c.gridZ = clamp(c.gridZ, heights)

        c.compartmentsX = clamp(c.compartmentsX, Self.compartmentRange(cells: c.gridX))
        c.compartmentsY = clamp(c.compartmentsY, Self.compartmentRange(cells: c.gridY))
        c.scoop = clamp(c.scoop, BinLimits.scoop)
        c.cylindersX = clamp(c.cylindersX, BinLimits.cylinders)
        c.cylindersY = clamp(c.cylindersY, BinLimits.cylinders)
        c.cylinderDiameter = clamp(c.cylinderDiameter, BinLimits.cylinderDiameter)
        c.cylinderHeight = clamp(c.cylinderHeight, BinLimits.cylinderHeight)
        c.cylinderDepth = clamp(c.cylinderDepth, BinLimits.cylinderDepth)

        if c.interior == .solid {
            // Above the storage height the block would rise past its default top.
            c.internalHeight = clamp(c.internalHeight, 0...max(BinDesign(c).storageHeight - 0.1, 0))
        } else {
            c.internalHeight = 0
        }

        if c.baseDivisionX.rawValue > BinLimits.baseDivision.rawValue { c.baseDivisionX = BinLimits.baseDivision }
        if c.baseDivisionY.rawValue > BinLimits.baseDivision.rawValue { c.baseDivisionY = BinLimits.baseDivision }

        switch c.holeStyle {
        case .magnet, .magnetAndScrew, .magnetAndScrewSlit: break
        case .none, .refined: c.onlyCorners = false
        }
        return c
    }

    private static func compartmentRange(cells: Double) -> ClosedRange<Int> {
        let perCells = max(1, Int((Double(BinLimits.compartmentsPerCell) * cells).rounded(.down)))
        return BinLimits.compartments.lowerBound...min(BinLimits.compartments.upperBound, perCells)
    }
}

/// How the page reads the bin's height (`gridz_define`). `HeightMode` lives in
/// `GridfinityRebuilt`, which never conforms to Cadova's parameter protocols.
public enum BinHeightStyle: String, CaseIterable, Sendable {
    case sevenMillimeterUnits, internalHeight, externalHeight

    public var mode: HeightMode {
        switch self {
        case .sevenMillimeterUnits: .units
        case .internalHeight: .internalMillimeters
        case .externalHeight: .externalMillimeters
        }
    }
}

/// The page's lip style (`style_lip`), raw value for raw value the same as `LipStyle`.
public enum BinLipStyle: Int, CaseIterable, Sendable {
    case regular = 0, removed, removedKeepHeight

    public var lipStyle: LipStyle {
        switch self {
        case .regular: .regular
        case .removed: .removed
        case .removedKeepHeight: .removedKeepHeight
        }
    }
}

/// The page's base division (`div_base_x`, `div_base_y`): the choices of `BaseDivision` up to
/// `BinLimits.baseDivision`, raw value for raw value the same.
public enum BinBaseDivision: Int, CaseIterable, Sendable {
    case auto = 0, one, two

    public var division: BaseDivision {
        switch self {
        case .auto: .auto
        case .one: .one
        case .two: .two
        }
    }
}

/// The plain values the bin page collects. The defaults are chosen for the page: a 3x2x6 bin
/// with one compartment, where the original's defaults (0 compartments) give a solid bin (Q1).
public struct BinInput: Sendable, Equatable {
    /// The single source of the page's default values.
    public static let defaults = BinInput()

    public var gridX = 3.0
    public var gridY = 2.0
    public var heightStyle: BinHeightStyle = .sevenMillimeterUnits
    public var unitsHeight = 6.0
    /// 34.8 mm inside and 42 mm overall are the same bin as 6 units.
    public var internalHeight = 34.8
    public var externalHeight = 42.0
    public var snapHeight = false
    public var lipStyle: BinLipStyle = .regular
    public var interior: BinInterior = .compartments
    public var compartmentsX = 1
    public var compartmentsY = 1
    public var tabStyle: TabStyle = .auto
    public var scoop = 1.0
    public var cylindersX = 3
    public var cylindersY = 2
    public var cylinderDiameter = 10.0
    public var cylinderHeight = 1.0
    public var cylinderDepth = 1.0
    public var cylinderOrientation: CylinderOrientation = .z
    public var internalBlockHeight = 0.0
    public var holeStyle: BinHoleStyle = .refined
    public var onlyCorners = false
    public var baseDivisionX: BinBaseDivision = .auto
    public var baseDivisionY: BinBaseDivision = .auto
    /// The color of the part named "Bin" (OpenSCAD's tomato). It does not change the geometry.
    public var color = Color(hex: "#FF6347")

    public init() {}

    /// The validated configuration, with the height from the field that matches `heightStyle`.
    public var configuration: BinConfiguration {
        var c = BinConfiguration()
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
        c.interior = interior
        c.compartmentsX = compartmentsX
        c.compartmentsY = compartmentsY
        c.tabStyle = tabStyle
        c.scoop = scoop
        c.cylindersX = cylindersX
        c.cylindersY = cylindersY
        c.cylinderDiameter = cylinderDiameter
        c.cylinderHeight = cylinderHeight
        c.cylinderDepth = cylinderDepth
        c.cylinderOrientation = cylinderOrientation
        c.internalHeight = internalBlockHeight
        c.holeStyle = holeStyle
        c.onlyCorners = onlyCorners
        c.baseDivisionX = baseDivisionX.division
        c.baseDivisionY = baseDivisionY.division
        return c.validated()
    }
}

extension BinInterior: ParameterChoice {
    public var displayName: String {
        switch self {
        case .compartments: "Compartments"
        case .cylinders: "Cylinders"
        case .solid: "Solid"
        }
    }
}

extension TabStyle: ParameterChoice {
    public var displayName: String {
        switch self {
        case .full: "Full"
        case .auto: "Auto"
        case .left: "Left"
        case .center: "Center"
        case .right: "Right"
        case .none: "None"
        }
    }
}

extension BinHoleStyle: ParameterChoice {
    public var displayName: String {
        switch self {
        case .none: "None"
        case .magnet: "Magnet"
        case .magnetAndScrew: "Magnet and screw"
        case .magnetAndScrewSlit: "Magnet and screw (printable slit)"
        case .refined: "Refined (no glue)"
        }
    }
}

extension CylinderOrientation: ParameterChoice {
    public var displayName: String {
        switch self {
        case .x: "Along X"
        case .y: "Along Y"
        case .z: "Vertical"
        }
    }
}

extension BinBaseDivision: ParameterChoice {
    public var displayName: String {
        switch self {
        case .auto: "Auto"
        case .one: "1"
        case .two: "2"
        }
    }
}

extension BinHeightStyle: ParameterChoice {
    public var displayName: String {
        switch self {
        case .sevenMillimeterUnits: "7 mm units"
        case .internalHeight: "Internal height"
        case .externalHeight: "Overall height"
        }
    }
}

extension BinLipStyle: ParameterChoice {
    public var displayName: String {
        switch self {
        case .regular: "Regular lip"
        case .removed: "No lip"
        case .removedKeepHeight: "No lip (same height)"
        }
    }
}
