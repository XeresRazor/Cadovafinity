import Cadova
import GridfinityRebuilt

/// How `LiteDesign` builds the tall bin's compartment cutters, which give the hollow its outline (Q33).
public enum LiteTallCut: Sendable, Hashable {
    /// The cutters themselves: `cutEqual` in a bin `height(20, 0)` tall, moved down `4 * h_base`.
    case cutters
    /// Each tall cutter's straight middle section as an extrusion (`TallCutterSection`): the same
    /// solid between z = -1 and 11.25, without the cutters' hulls.
    case prism
}

/// A lite bin built from a `LiteConfiguration`.
///
/// Port of gridfinity-rebuilt-lite.scad lines 65 to 136 (`gridfinityLite`), the union of two parts:
/// - A: the bin (`gridfinityInit` with the compartments) and its feet (`gridfinityBase`), minus
///   the hollow `(core + slab) - tall`;
/// - B: the bin minus `core - tall`, moved down 1.6 mm and kept between z = 5 and 7.4 (Q34).
///
/// `core` is the feet shrunk by `2 * d_wall`, cut to the interior footprint, under `2 * h_base` and
/// above the floor; `slab` is the footprint from `h_base + d_clear`, `h_base` tall; `tall` is a bin
/// `height(20, 0)` (135 mm) tall with the same compartments, moved down `4 * h_base`. Inside the
/// footprint and under 10.25 mm the tall bin is solid except for its cutters, and its wall lies
/// outside the footprint, so `X - tall` is `X` intersected with the tall bin's cutters (Q33). The
/// design builds that intersection and never the tall bin's block. Each of the two cutter sets
/// (the bin's and the tall bin's) is built once and shared by both parts.
///
/// `geometry()` keeps OpenSCAD's placement: the feet at z = 0, centered on the origin in X and Y.
public struct LiteDesign: Sendable {
    public let configuration: LiteConfiguration
    let d = Dimensions.standard

    public init(_ configuration: LiteConfiguration) {
        self.configuration = configuration
    }

    var c: LiteConfiguration { configuration }

    /// The fillet construction the page uses, the standard bin's (exact sums, 45 sphere segments).
    public static let productionFillets = BinDesign.productionFillets

    /// The tall cut the page uses, chosen by the benchmark
    /// (docs/superpowers/notes/2026-11-21-lite-build-times.md).
    public static let productionTallCut = LiteTallCut.cutters

    /// The height range of the prism tall cut: from under the core's lowest floor (0.3935) to above
    /// the slab's top (`2 * h_base + d_clear`), inside the tall cutters' straight part (from -7.2).
    static let prismRange = -1.0...(2 * Dimensions.standard.hBase + Dimensions.standard.dClear + 1)

    /// `$dh`: `height(gridz, gridz_define, style_lip, enable_zsnap)`.
    public var storageHeight: Double {
        d.binHeight(c.gridZ, mode: c.heightMode, lip: c.lipStyle, snap: c.snapHeight)
    }

    /// The lip style the bin's wall and cutters see (`$style_lip`).
    var wallLipStyle: LipStyle { c.lipStyleShapesWall ? c.lipStyle : .regular }

    /// The top of the bin: the wall's top, plus the lip when the wall has one.
    public var topHeight: Double { storageHeight + d.hBase + (wallLipStyle == .regular ? d.hLip : 0) }

    /// The outside size in mm (`gx * l_grid - 0.5`).
    public var width: Double { c.gridX * d.lGrid - 0.5 }
    public var depth: Double { c.gridY * d.lGrid - 0.5 }

    /// Tabs exist only when `($dh + h_base) / 7 >= 3` (`zsmall` false, Q26).
    public var tabsPossible: Bool { (storageHeight + d.hBase) / 7 >= 3 }

    /// `height(20, 0)`: the storage height of the tall bin, 135 mm. No geometry case can see this
    /// value above about 41 mm (only the sizes test's 135 does): every tall bin that high has the
    /// same straight cutter section under z = 10.25, so only a much lower bin (whose tab region
    /// reaches into the hollow, as at `binHeight(6)`) changes the part.
    public var tallHeight: Double { d.binHeight(20) }

    /// The interior footprint `gx * l - 0.5005 - 2 * d_wall` by `gy * l - 0.5005 - 2 * d_wall`. Only
    /// the core cases see the 0.5005 (0.5 fails them); the hollows, the parts and the whole bin are
    /// the same with 0.5: the hollow's sides are the tall cutters' faces, 0.0032 mm inside this
    /// footprint because OpenSCAD's polygonal sphere has no vertex at its equator, so the footprint
    /// only clips the core where the cutters clip it again.
    var footprintLength: Double { c.gridX * d.lGrid - 0.5005 - d.dWall * 2 }
    var footprintWidth: Double { c.gridY * d.lGrid - 0.5005 - d.dWall * 2 }

    /// A box over the whole bin in X and Y, from `z` up by `height`: OpenSCAD's
    /// `rounded_rectangle(gx * 1000, gy * 1000, ...)` clip blocks, whose corners lie far outside (Q10).
    func block(z: Double, height: Double) -> any Geometry3D {
        Box([c.gridX * 1000, c.gridY * 1000, height]).aligned(at: .centerXY).translated(z: z)
    }

    /// The bin of lines 69 and 103: `gridfinityInit(gx, gy, $dh, 0, l)`.
    public func bin(fillets: FilletSettings = .matchingEnvironment) -> BinGeometry {
        BinGeometry(gridX: c.gridX, gridY: c.gridY, height: storageHeight, lipStyle: wallLipStyle,
                    dimensions: d, fillets: fillets)
    }

    /// The tall bin of lines 92 and 123: `gridfinityInit(gx, gy, height(20, 0), 0, l)`, always with
    /// the regular lip (its lip and tabs lie far above the hollow). No test can see this lip style:
    /// with `wallLipStyle` instead every case still passes, since the lip and its relief cuts of a
    /// 135 mm bin lie far above z = 10.25.
    public func tallBin(fillets: FilletSettings = .matchingEnvironment) -> BinGeometry {
        BinGeometry(gridX: c.gridX, gridY: c.gridY, height: tallHeight, lipStyle: .regular,
                    dimensions: d, fillets: fillets)
    }

    /// The children of `gridfinityLite`: `cutEqual(divx, divy, style_tab, scoop_weight = 0)` in `bin`.
    public func compartments(in bin: BinGeometry) -> any Geometry3D {
        bin.cutEqual(countX: c.compartmentsX, countY: c.compartmentsY, tab: c.tabStyle.rawValue, scoop: 0)
    }

    /// The bin with its compartments (`gridfinityInit` with the children).
    public func shell(cornerSegments: Int? = nil, fillets: FilletSettings = .matchingEnvironment) -> any Geometry3D {
        let bin = self.bin(fillets: fillets)
        return bin.shell(cutting: compartments(in: bin), cornerSegments: cornerSegments)
    }

    /// The feet of line 71: `gridfinityBase(gx, gy, l, div_base_x, div_base_y, style_hole, only_corners)`.
    public func base() -> any Geometry3D {
        d.gridfinityBase(
            gridX: c.gridX, gridY: c.gridY, length: d.lGrid,
            divisionX: Double(c.baseDivisionX.rawValue), divisionY: Double(c.baseDivisionY.rawValue),
            styleHole: c.holeStyle.rawValue, onlyCorners: c.onlyCorners
        )
    }

    /// Lines 76 to 86: the feet shrunk by `2 * d_wall` (larger holes, so the bin keeps a boss of
    /// `d_wall` around each), under `2 * h_base`, inside the footprint, above the floor.
    public func core() -> any Geometry3D {
        let l = d.lGrid
        return d.gridfinityBase(
            gridX: c.gridX, gridY: c.gridY, length: l,
            divisionX: Double(c.baseDivisionX.rawValue), divisionY: Double(c.baseDivisionY.rawValue),
            styleHole: c.holeStyle.rawValue, offset: -2 * d.dWall, finalCut: false, onlyCorners: c.onlyCorners
        )
        .subtracting {
            Box([c.gridX * l, c.gridY * l, 1000]).translated(x: -c.gridX * l / 2, y: -c.gridY * l / 2, z: 2 * d.hBase)
        }
        .intersecting {
            roundedRectangle(length: footprintLength, width: footprintWidth, height: 1000, radius: d.rF2)
                .translated(z: -1)
        }
        .intersecting { block(z: c.bottomThickness, height: 1000) }
    }

    /// Lines 87 and 88: the footprint from `h_base + d_clear`, `h_base` tall.
    public func slab() -> any Geometry3D {
        roundedRectangle(length: footprintLength, width: footprintWidth, height: d.hBase, radius: d.rF2)
            .translated(z: d.hBase + d.dClear)
    }

    /// The tall bin's compartment cutters in their place (moved down `4 * h_base`).
    public func tallCut(fillets: FilletSettings = .matchingEnvironment,
                        construction: LiteTallCut = .cutters) -> any Geometry3D {
        switch construction {
        case .cutters:
            return compartments(in: tallBin(fillets: fillets)).translated(z: -4 * d.hBase)
        case .prism:
            let tall = tallBin(fillets: fillets)
            return TallCutterSection(bin: tall, countX: c.compartmentsX, countY: c.compartmentsY, z: Self.prismRange)
        }
    }

    func hollowA(core: any Geometry3D, tall: any Geometry3D) -> any Geometry3D {
        Union { core; slab() }.intersecting { tall }
    }

    func hollowB(core: any Geometry3D, tall: any Geometry3D) -> any Geometry3D {
        core.intersecting { tall }
    }

    func partA(shell: any Geometry3D, hollow: any Geometry3D) -> any Geometry3D {
        Union { shell; base() }.subtracting { hollow }
    }

    /// The pre-move range 6.6 to 9 is what the clip at z = 9 (before the move) and the one under
    /// z = 5 (after it) leave; the shell has nothing under z = 5.1 (Q34).
    func partB(shell: any Geometry3D, hollow: any Geometry3D) -> any Geometry3D {
        shell.subtracting { hollow }
            .intersecting { block(z: 5 + 1.6, height: 9 - (5 + 1.6)) }
            .translated(z: -1.6)
    }

    /// `(core + slab) - tall`, the hollow part A loses.
    public func hollowA(fillets: FilletSettings = .matchingEnvironment,
                        tallCut construction: LiteTallCut = .cutters) -> any Geometry3D {
        hollowA(core: core(), tall: tallCut(fillets: fillets, construction: construction))
    }

    /// `core - tall`, the hollow part B loses.
    public func hollowB(fillets: FilletSettings = .matchingEnvironment,
                        tallCut construction: LiteTallCut = .cutters) -> any Geometry3D {
        hollowB(core: core(), tall: tallCut(fillets: fillets, construction: construction))
    }

    /// Part A: the bin and its feet minus `hollowA`.
    public func partA(cornerSegments: Int? = nil, fillets: FilletSettings = .matchingEnvironment,
                      tallCut construction: LiteTallCut = .cutters) -> any Geometry3D {
        partA(shell: shell(cornerSegments: cornerSegments, fillets: fillets),
              hollow: hollowA(fillets: fillets, tallCut: construction))
    }

    /// Part B: the bin minus `hollowB`, moved down 1.6 mm and kept between z = 5 and 7.4.
    public func partB(cornerSegments: Int? = nil, fillets: FilletSettings = .matchingEnvironment,
                      tallCut construction: LiteTallCut = .cutters) -> any Geometry3D {
        partB(shell: shell(cornerSegments: cornerSegments, fillets: fillets),
              hollow: hollowB(fillets: fillets, tallCut: construction))
    }

    /// The lite bin in OpenSCAD's placement. `cornerSegments` 16 matches `$fn = 64` references.
    public func geometry(cornerSegments: Int? = nil, fillets: FilletSettings = .matchingEnvironment,
                         tallCut construction: LiteTallCut = .cutters) -> any Geometry3D {
        let shell = self.shell(cornerSegments: cornerSegments, fillets: fillets)
        let core = self.core()
        let tall = tallCut(fillets: fillets, construction: construction)
        return Union {
            partA(shell: shell, hollow: hollowA(core: core, tall: tall))
            partB(shell: shell, hollow: hollowB(core: core, tall: tall))
        }
    }

    /// The geometry the page builds and downloads.
    public func productionGeometry() -> any Geometry3D {
        geometry(fillets: Self.productionFillets, tallCut: Self.productionTallCut)
    }
}
