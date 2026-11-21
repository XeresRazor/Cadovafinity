import Cadova
import Foundation
import GridfinityRebuilt

/// The derived values of gridfinity-spiral-vase.scad (lines 76 to 99), computed once from a
/// `VaseConfiguration`, with the file's modules as methods (the other Vase*.swift files).
///
/// OpenSCAD keeps these as file-level variables that every module reads. Names follow the
/// OpenSCAD variables in camelCase.
///
/// The configuration must be validated (`VaseConfiguration.validated()`, which
/// `VaseInput.configuration` applies): values outside `VaseLimits` can trap (no compartments, or
/// a grid of 0 cells) or build broken geometry.
public struct VaseGeometry: Sendable {
    /// `d_tabh` in standard.scad: the tab's height, measured from the inner wall.
    public static let dTabh = 15.85
    /// `d_tabw` in standard.scad: the widest tab.
    public static let dTabw = 42.0

    public let configuration: VaseConfiguration
    public let d: Dimensions

    /// d_bottom: the floor thickness, `layer * max(bottom_layer, 1)`.
    public let dBottom: Double
    /// x_l: the side of the X cutout square, half a cell.
    public let xL: Double
    /// dht: the height in mm before the snap and before subtracting `h_base`.
    public let rawHeight: Double
    /// d_height, the file's `$dh`: the storage height.
    public let height: Double
    /// f2c: the fillet to chamfer ratio.
    public let f2c: Double
    /// me: the room for a funnel in a compartment.
    public let me: Double
    /// m: the funnel size.
    public let m: Double
    /// d_ramp: the scoop ramp's size.
    public let dRamp: Double
    /// d_edge: the free space beside a 42 mm tab in a compartment.
    public let dEdge: Double
    /// n_st: the tab style the bin gets.
    public let tabStyle: VaseTabStyle
    /// Whether the bin can have tabs: more than 3 in `gridz` (line 87) and, with
    /// `keepTabsAboveBed`, a tab wedge that stays above the bed (QV1). It does not depend on the
    /// tab style; without it every style builds the bin without tabs.
    public let tabsPossible: Bool
    /// n_x: the number of tabs.
    public let tabCopies: Int
    /// spacing: the compartment pitch along X.
    public let spacing: Double
    /// shift: the right and left styles' tab offset, in units of `dEdge`.
    public let shift: Double
    /// `d_tabh * cos(a_tab)`: how far the tab reaches in from the outer wall.
    public let tabRun: Double
    /// `d_tabh * sin(a_tab)`: half the tab's height at the wall.
    public let tabRise: Double

    public init(_ c: VaseConfiguration, dimensions d: Dimensions = .standard) {
        configuration = c
        self.d = d
        let l = d.lGrid, gx = Double(c.gridX), n = Double(c.compartments)
        dBottom = c.layer * Double(max(c.bottomLayers, 1))
        xL = l / 2
        switch c.heightMode {
        case .units: rawHeight = c.gridZ * 7
        case .internalMillimeters: rawHeight = d.hBot + c.gridZ + d.hBase
        case .externalMillimeters: rawHeight = c.gridZ - (c.lip ? c.lipHeightAllowance : 0)
        }
        let remainder = abs(rawHeight).truncatingRemainder(dividingBy: 7)
        height = (c.snapHeight ? (remainder == 0 ? rawHeight : rawHeight + 7 - remainder) : rawHeight) - d.hBase
        f2c = 2.0.squareRoot() * (2.0.squareRoot() - 1)
        me = (gx * l - 0.5) / n - c.nozzle * 4 - d.rFo1 - 12.7 - 4
        m = min(Self.dTabw / 1.8 + max(0, me), Self.dTabw / 1.25)
        dRamp = f2c * (l * ((height - 2) / 7 + 1) / 12 - d.rF2) + d.dWall2
        dEdge = ((gx * l - 0.5) / n - Self.dTabw - d.rFo1) / 2
        let angle = c.tabAngle * Double.pi / 180
        tabRun = Self.dTabh * cos(angle)
        tabRise = Self.dTabh * sin(angle)
        // Line 87, plus the bed gate (QV1): the wedge's lowest point is height + 2.1 - 2 * tabRise.
        tabsPossible = !(c.gridZ <= 3 || (c.keepTabsAboveBed && height + 2.1 - 2 * tabRise < 0))
        let s = c.tabStyle
        tabStyle = !tabsPossible ? .none
            : dEdge < 2 && s != .continuous && s != .none ? .broken
            : s == .broken && c.compartments <= 1 ? .continuous
            : s
        tabCopies = tabStyle == .continuous ? 1 : c.compartments
        spacing = (gx * l - 0.5) / n
        shift = tabStyle == .right ? -1 : tabStyle == .left ? 1 : 0
    }

    var c: VaseConfiguration { configuration }
    var l: Double { d.lGrid }
    var gx: Double { Double(configuration.gridX) }
    var gy: Double { Double(configuration.gridY) }

    /// The vase's inner wall, `nozzle * 2` (the file's `profile_wall_sub_sub`, Q15).
    public var innerWall: Double { 2 * configuration.nozzle }

    /// shiftauto: the auto style moves the first tab toward -X and the last toward +X.
    public func shiftAuto(_ a: Int, _ b: Int) -> Double {
        tabStyle != .auto ? 0 : a == 1 ? -1 : a == b ? 1 : 0
    }

    /// xFunc[style_base](i, j): whether cell (i, j), counted from 1, gets an X cutout.
    public func hasCutout(_ i: Int, _ j: Int) -> Bool {
        let gx = configuration.gridX, gy = configuration.gridY
        let corner = (i == 1 || i == gx) && (j == 1 || j == gy)
        switch configuration.baseStyle {
        case .all: return true
        case .corners: return corner
        case .edges: return i == 1 || i == gx || j == 1 || j == gy
        case .auto: return corner || (i % 2 == 1 && j % 2 == 1)
        case .none: return false
        }
    }
}

/// OpenSCAD `offset(delta = amount)`: a mitered offset. OpenSCAD's miter limit is 1e6; Cadova's
/// default of 5 would bevel corners sharper than about 23 degrees.
func offsetDelta(_ shape: any Geometry2D, _ amount: Double) -> any Geometry2D {
    shape.offset(amount: amount, style: .miter).withMiterLimit(1_000_000)
}

/// `copy_mirror` in 2D: the shape and its mirror image across the line normal to `axis`.
func copyMirror2D(_ shape: any Geometry2D, along axis: Axis2D) -> any Geometry2D {
    Union {
        shape
        shape.flipped(along: [axis])
    }
}

/// `pattern_circular` in 2D: `n` copies rotated by `i * 360 / n` for `i` in `1...n`.
func vasePatternCircular2D(count n: Int, _ shape: any Geometry2D) -> any Geometry2D {
    Union {
        for i in 1...max(n, 1) {
            shape.rotated(Angle(degrees: Double(i) * 360 / Double(max(n, 1))))
        }
    }
}
