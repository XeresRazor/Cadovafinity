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
