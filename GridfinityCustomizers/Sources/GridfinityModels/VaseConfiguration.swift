import GridfinityRebuilt

/// style_tab of gridfinity-spiral-vase.scad: how the tabs are laid out.
public enum VaseTabStyle: Int, Sendable, CaseIterable {
    /// One tab across the bin.
    case continuous = 0
    /// One tab per compartment, as wide as the compartment less `r_fo1`.
    case broken
    /// One 42 mm tab per compartment: the first moved toward -X, the last toward +X, the others centered.
    case auto
    /// 42 mm tabs moved toward -X by the free space beside them (the original's "right").
    case right
    /// 42 mm tabs centered in their compartments.
    case center
    /// 42 mm tabs moved toward +X by the free space beside them (the original's "left").
    case left
    /// No tabs.
    case none
}

/// style_base: the cells whose floor gets an X-shaped slot for a base. `none` also leaves the
/// cross off the base.
public enum VaseBaseStyle: Int, Sendable, CaseIterable {
    case all = 0, corners, edges, auto, none
}

/// The settings of gridfinity-spiral-vase.scad, with its defaults.
public struct VaseConfiguration: Sendable, Equatable {
    /// nozzle: the slicer's extrusion width in mm; walls are twice this.
    public var nozzle = 0.6
    /// layer: the slicer's layer height in mm.
    public var layer = 0.35
    /// bottom_layer: solid layers at the bottom; 0 leaves the bin without a floor.
    public var bottomLayers = 3
    /// gridx, gridy: cells along X and Y.
    public var gridX = 1
    public var gridY = 1
    /// gridz: the height, in the unit `heightMode` gives it.
    public var gridZ = 6.0
    /// gridz_define
    public var heightMode: HeightMode = .units
    /// n_divx: compartments along X.
    public var compartments = 2
    /// enable_holes: magnet holes in the base.
    public var magnetHoles = true
    /// enable_zsnap
    public var snapHeight = false
    /// enable_lip
    public var lip = true
    /// enable_scoop_chamfer
    public var scoop = true
    /// enable_funnel
    public var funnel = true
    /// enable_inset
    public var inset = true
    /// enable_pinch
    public var pinch = true
    /// style_tab
    public var tabStyle: VaseTabStyle = .continuous
    /// style_base
    public var baseStyle: VaseBaseStyle = .all
    /// a_tab: the tab angle in degrees. The vase file sets 40 for the whole file, where
    /// standard.scad has 36 (Q15).
    public var tabAngle = 40.0
    /// What height mode 2 subtracts with the lip: the vase file uses 3.8, not `h_lip` (Q14).
    public var lipHeightAllowance = 3.8
    /// Drops the tabs when their wedge would reach below the bed (QV1). False reproduces the
    /// original, whose only tab gate is `gridz <= 3`.
    public var keepTabsAboveBed = true

    public init() {}
}
