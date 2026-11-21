import Cadova
import GridfinityRebuilt

/// What the bin's height value means (gridz_define).
public enum VaseHeightStyle: String, Sendable, CaseIterable {
    case sevenMillimeterUnits = "units"
    case internalHeight = "internal"
    case externalHeight = "external"

    public var mode: HeightMode {
        switch self {
        case .sevenMillimeterUnits: .units
        case .internalHeight: .internalMillimeters
        case .externalHeight: .externalMillimeters
        }
    }
}

/// The plain values the customizer collects, with the defaults of gridfinity-spiral-vase.scad.
/// The tab angle, the lip allowance and `keepTabsAboveBed` are not offered: they keep the
/// defaults of `VaseConfiguration`.
public struct VaseInput: Sendable, Equatable {
    /// The single source of the customizer's default values.
    public static let defaults = VaseInput()

    public var nozzle = 0.6
    public var layer = 0.35
    public var bottomLayers = 3
    public var gridX = 1
    public var gridY = 1
    public var heightStyle: VaseHeightStyle = .sevenMillimeterUnits
    public var unitsHeight = 6.0
    /// 6 units: 42 - h_base - h_bot.
    public var internalHeight = 34.8
    /// 6 units with the lip: 42 + 3.8.
    public var externalHeight = 45.8
    public var snapHeight = false
    public var compartments = 2
    public var tabStyle: VaseTabStyle = .continuous
    public var funnel = true
    public var lip = true
    public var pinch = true
    public var scoop = true
    public var inset = true
    public var magnetHoles = true
    public var baseStyle: VaseBaseStyle = .all
    /// The color of the parts in the exported 3MF, the original's "tomato". It does not change
    /// the geometry, so `configuration` does not carry it.
    public var color = Color(hex: "#FF6347")

    public init() {}

    /// The validated configuration. The height comes from the field of the height style; the
    /// units style does not snap (its values are whole units). Without the lip there is no
    /// pinch (QV6), and without the scoop no front inset.
    public var configuration: VaseConfiguration {
        var c = VaseConfiguration()
        c.nozzle = nozzle; c.layer = layer; c.bottomLayers = bottomLayers
        c.gridX = gridX; c.gridY = gridY
        c.heightMode = heightStyle.mode
        switch heightStyle {
        case .sevenMillimeterUnits: c.gridZ = unitsHeight; c.snapHeight = false
        case .internalHeight: c.gridZ = internalHeight; c.snapHeight = snapHeight
        case .externalHeight: c.gridZ = externalHeight; c.snapHeight = snapHeight
        }
        c.compartments = compartments
        c.tabStyle = tabStyle
        c.funnel = funnel
        c.lip = lip
        c.pinch = lip && pinch
        c.scoop = scoop
        c.inset = scoop && inset
        c.magnetHoles = magnetHoles
        c.baseStyle = baseStyle
        return c.validated()
    }
}

extension VaseTabStyle: ParameterChoice {
    public var displayName: String {
        switch self {
        case .continuous: "Continuous"
        case .broken: "Broken"
        case .auto: "Auto"
        case .right: "Right"
        case .center: "Center"
        case .left: "Left"
        case .none: "None"
        }
    }
}

extension VaseBaseStyle: ParameterChoice {
    public var displayName: String {
        switch self {
        case .all: "All cells"
        case .corners: "Corners"
        case .edges: "Edges"
        case .auto: "Auto"
        case .none: "None"
        }
    }
}

extension VaseHeightStyle: ParameterChoice {
    public var displayName: String {
        switch self {
        case .sevenMillimeterUnits: "7 mm units"
        case .internalHeight: "Internal height"
        case .externalHeight: "Overall height"
        }
    }
}
