import Cadova
import GridfinityRebuilt

/// A standard bin built from a `BinConfiguration`.
///
/// Port of gridfinity-rebuilt-bins.scad lines 87 to 100: `gridfinityInit` with the interior's
/// cutters as its children, plus `gridfinityBase`. `geometry()` keeps OpenSCAD's placement, with
/// the feet at z = 0 and the bin centered on the origin in X and Y.
public struct BinDesign: Sendable {
    public let configuration: BinConfiguration
    let d = Dimensions.standard

    public init(_ configuration: BinConfiguration) {
        self.configuration = configuration
    }

    var c: BinConfiguration { configuration }

    /// The fillet construction the page uses: the exact Minkowski sum with OpenSCAD's sphere count
    /// for `r_f2` at `$fa = 8`, `$fs = 0.25`, chosen by the fillet spike
    /// (docs/superpowers/notes/2026-11-21-bin-fillet-spike.md) and re-checked by the benchmark.
    public static let productionFillets = FilletSettings(construction: .exact, segments: 45)

    /// `$dh`: `height(gridz, gridz_define, style_lip, enable_zsnap)`.
    public var storageHeight: Double {
        d.binHeight(c.gridZ, mode: c.heightMode, lip: c.lipStyle, snap: c.snapHeight)
    }

    /// The lip style the wall and the cutters see (`$style_lip`).
    var wallLipStyle: LipStyle { c.lipStyleShapesWall ? c.lipStyle : .regular }

    /// The top of the bin: the wall's top, plus the lip when the wall has one.
    public var topHeight: Double { storageHeight + d.hBase + (wallLipStyle == .regular ? d.hLip : 0) }

    /// The outside size in mm (`gx * l_grid - 0.5`).
    public var width: Double { c.gridX * d.lGrid - 0.5 }
    public var depth: Double { c.gridY * d.lGrid - 0.5 }

    /// Tabs exist only when `($dh + h_base) / 7 >= 3` (`zsmall` false, Q26).
    public var tabsPossible: Bool { (storageHeight + d.hBase) / 7 >= 3 }

    /// The width of each compartment of `cutEqual` (`xlen` in `block_cutter`).
    public var compartmentWidth: Double {
        (c.gridX * d.lGrid + d.dMagic) / Double(max(c.compartmentsX, 1)) - d.dDiv
    }

    /// The depth of each compartment of `cutEqual` along Y (`ylen` in `block_cutter`).
    public var compartmentDepth: Double {
        (c.gridY * d.lGrid + d.dMagic) / Double(max(c.compartmentsY, 1)) - d.dDiv
    }

    /// Whether each compartment's label tab spans its whole width: tabs are possible, the style is
    /// not None, and either the style is Full or the compartment is too narrow for the partial-tab
    /// branch of `block_cutter` (`xlen - d_tabw > 4 * r_f2`, over 53.2 mm), which opens the pocket
    /// beside a narrower tab. Such a tab closes the top of a shallow compartment (Q30).
    public var tabSpansCompartmentWidth: Bool {
        tabsPossible && c.tabStyle != .none
            && (c.tabStyle == .full || compartmentWidth - d.dTabw <= 4 * d.rF2)
    }

    /// Whether the label tab can close a shallow compartment: it spans the compartment's width and
    /// the scoop is above 0. Without a scoop OpenSCAD leaves every compartment open (Q30).
    public var tabClosesShallowCompartments: Bool { tabSpansCompartmentWidth && c.scoop > 0 }

    /// The pairs of cylinders that overlap along their common axis. Cylinders along X (or Y) stand
    /// in rows of `cdivx` (or `cdivy`) on one axis, `(gridx_mm - 2) / cdivx` apart and `2 * ch` long,
    /// so two of them `k` places apart overlap when `k` spacings are under that length. Each such
    /// pair is a boolean of two coaxial cylinders, and their number sets the build time. Vertical
    /// cylinders have none.
    public var overlappingCylinderPairs: Int {
        let along: Int, across: Int, cells: Double
        switch c.cylinderOrientation {
        case .x: (along, across, cells) = (c.cylindersX, c.cylindersY, c.gridX)
        case .y: (along, across, cells) = (c.cylindersY, c.cylindersX, c.gridY)
        case .z: return 0
        }
        guard along > 1 else { return 0 }
        let spacing = (cells * d.lGrid - 2) / Double(along)
        var perRow = 0
        for k in 1..<along where Double(k) * spacing < 2 * c.cylinderHeight { perRow += along - k }
        return perRow * max(across, 0)
    }

    /// The values `gridfinityInit` passes to its children.
    public func bin(fillets: FilletSettings = .matchingEnvironment) -> BinGeometry {
        BinGeometry(gridX: c.gridX, gridY: c.gridY, height: storageHeight, internalHeight: c.internalHeight,
                    lipStyle: wallLipStyle, dimensions: d, fillets: fillets)
    }

    /// The children of `gridfinityInit`: nil for the solid interior.
    public func interiorCut(fillets: FilletSettings = .matchingEnvironment) -> (any Geometry3D)? {
        let geometry = bin(fillets: fillets)
        switch c.interior {
        case .compartments:
            return geometry.cutEqual(countX: c.compartmentsX, countY: c.compartmentsY,
                                     tab: c.tabStyle.rawValue, scoop: c.scoop)
        case .cylinders:
            return geometry.cutCylinders(countX: c.cylindersX, countY: c.cylindersY, diameter: c.cylinderDiameter,
                                         cylinderHeight: c.cylinderHeight, depth: c.cylinderDepth,
                                         orientation: c.cylinderOrientation.rawValue)
        case .solid:
            return nil
        }
    }

    /// The bin in OpenSCAD's placement (feet at z = 0). `cornerSegments` 16 matches `$fn = 64` references.
    public func geometry(cornerSegments: Int? = nil, fillets: FilletSettings = .matchingEnvironment) -> any Geometry3D {
        Union {
            bin(fillets: fillets).shell(cutting: interiorCut(fillets: fillets), cornerSegments: cornerSegments)
            d.gridfinityBase(
                gridX: c.gridX, gridY: c.gridY, length: d.lGrid,
                divisionX: Double(c.baseDivisionX.rawValue), divisionY: Double(c.baseDivisionY.rawValue),
                styleHole: c.holeStyle.rawValue, onlyCorners: c.onlyCorners
            )
        }
    }

    /// The geometry the page builds and downloads.
    public func productionGeometry() -> any Geometry3D { geometry(fillets: Self.productionFillets) }
}
