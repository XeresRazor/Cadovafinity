import GridfinityRebuilt

/// What fills a bin's interior. In gridfinity-rebuilt-bins.scad compartments need `divx` and
/// `divy` above 0, cylinders `cdivx` and `cdivy` above 0, and anything else is solid (Q1).
public enum BinInterior: String, CaseIterable, Sendable {
    case compartments, cylinders, solid
}

/// `style_tab`: the tabs of the compartments.
public enum TabStyle: Int, CaseIterable, Sendable {
    case full = 0, auto, left, center, right, none
}

/// The bin's `style_hole`: the holes under each foot.
public enum BinHoleStyle: Int, CaseIterable, Sendable {
    /// No holes.
    case none = 0
    /// Magnet holes only.
    case magnet
    /// Magnet and screw holes, without the printable slit.
    case magnetAndScrew
    /// Magnet and screw holes with the printable slit.
    case magnetAndScrewSlit
    /// Gridfinity Refined holes (no glue needed).
    case refined
}

/// `c_orientation`: the axis the cylindrical cut-outs lie along.
public enum CylinderOrientation: Int, CaseIterable, Sendable {
    case x = 0, y, z
}

/// `div_base_x`, `div_base_y`: feet per grid cell along one axis, or automatic.
public enum BaseDivision: Int, CaseIterable, Sendable {
    case auto = 0, one, two, three, four
}

/// The settings of a standard bin, as gridfinity-rebuilt-bins.scad names them. The defaults are
/// the file's, so the default configuration is the original's solid 3x2x6 bin.
public struct BinConfiguration: Sendable {
    /// gridx, gridy: the size in grid cells (half cells allowed).
    public var gridX = 3.0
    public var gridY = 2.0
    /// gridz, read as `heightMode` says (gridz_define).
    public var gridZ = 6.0
    public var heightMode: HeightMode = .units
    /// enable_zsnap
    public var snapHeight = false
    /// style_lip
    public var lipStyle: LipStyle = .regular
    /// Compartments (divx, divy above 0), cylinders (cdivx, cdivy above 0) or solid.
    public var interior: BinInterior = .solid
    /// divx, divy
    public var compartmentsX = 1
    public var compartmentsY = 1
    /// style_tab
    public var tabStyle: TabStyle = .auto
    /// scoop
    public var scoop = 1.0
    /// cdivx, cdivy
    public var cylindersX = 1
    public var cylindersY = 1
    /// cd, ch, c_depth, c_orientation
    public var cylinderDiameter = 10.0
    public var cylinderHeight = 1.0
    public var cylinderDepth = 1.0
    public var cylinderOrientation: CylinderOrientation = .z
    /// height_internal: the internal block height in mm; 0 uses the default.
    public var internalHeight = 0.0
    /// style_hole, only_corners
    public var holeStyle: BinHoleStyle = .refined
    public var onlyCorners = false
    /// div_base_x, div_base_y
    public var baseDivisionX: BaseDivision = .auto
    public var baseDivisionY: BaseDivision = .auto
    /// Whether the wall and the cutters follow `lipStyle`. gridfinity-rebuilt-bins.scad does not pass
    /// `style_lip` to `gridfinityInit`, so in the original only the height follows it and the lip
    /// always stays (Q21). The port removes the lip as the style says; `openSCADOriginal` turns this off.
    public var lipStyleShapesWall = true

    public init() {}

    /// The defaults with `lipStyleShapesWall` off: the bin exactly as gridfinity-rebuilt-bins.scad builds it.
    public static var openSCADOriginal: BinConfiguration {
        var c = BinConfiguration()
        c.lipStyleShapesWall = false
        return c
    }
}
