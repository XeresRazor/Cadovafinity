import GridfinityRebuilt

/// The lite bin's `style_hole`: the holes under each foot. gridfinity-rebuilt-lite.scad offers 0 to
/// 3; the refined hole (4) ignores the core's offset and would leave no boss around it (Q9).
public enum LiteHoleStyle: Int, CaseIterable, Sendable {
    /// No holes.
    case none = 0
    /// Magnet holes only.
    case magnet
    /// Magnet and screw holes, without the printable slit.
    case magnetAndScrew
    /// Magnet and screw holes with the printable slit.
    case magnetAndScrewSlit
}

/// The settings of a lite bin, as gridfinity-rebuilt-lite.scad names them. The defaults are the
/// file's: a 3x3x6 bin with 2 x 2 compartments, auto tabs, no holes and a 1 mm floor. The scoop is
/// always off (the file passes `scoop_weight = 0`).
public struct LiteConfiguration: Sendable {
    /// gridx, gridy: the size in grid cells (half cells allowed).
    public var gridX = 3.0
    public var gridY = 3.0
    /// gridz, read as `heightMode` says (gridz_define).
    public var gridZ = 6.0
    public var heightMode: HeightMode = .units
    /// enable_zsnap
    public var snapHeight = false
    /// style_lip
    public var lipStyle: LipStyle = .regular
    /// divx, divy: at least 1 each (Q8).
    public var compartmentsX = 2
    public var compartmentsY = 2
    /// style_tab
    public var tabStyle: TabStyle = .auto
    /// style_hole, only_corners
    public var holeStyle: LiteHoleStyle = .none
    public var onlyCorners = false
    /// div_base_x, div_base_y
    public var baseDivisionX: BaseDivision = .auto
    public var baseDivisionY: BaseDivision = .auto
    /// bottom_layer: the floor under the hollow, in mm. The floor is never thinner than 0.3935 mm,
    /// where the shrunken foot starts (Q32).
    public var bottomThickness = 1.0
    /// Whether the bin's wall and cutters follow `lipStyle`. gridfinity-rebuilt-lite.scad does not
    /// pass `style_lip` to `gridfinityInit`, so in the original only the height follows it and the
    /// lip always stays (Q21, Q31). The port removes the lip as the style says; `openSCADOriginal`
    /// turns this off.
    public var lipStyleShapesWall = true

    public init() {}

    /// The defaults with `lipStyleShapesWall` off: the bin exactly as gridfinity-rebuilt-lite.scad builds it.
    public static var openSCADOriginal: LiteConfiguration {
        var c = LiteConfiguration()
        c.lipStyleShapesWall = false
        return c
    }
}
