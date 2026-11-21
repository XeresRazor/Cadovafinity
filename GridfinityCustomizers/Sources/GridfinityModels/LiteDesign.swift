import Foundation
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

    /// The tall cut the page uses: `.prism` where it is the same solid as the tall cutters
    /// (`tallCuttersAreMainPieces`), which is faster (docs/superpowers/notes/2026-11-21-lite-build-times.md),
    /// and `.cutters` otherwise, so the page always builds the original's hollow.
    public var productionTallCut: LiteTallCut { tallCuttersAreMainPieces(tab: c.tabStyle) ? .prism : .cutters }

    /// The side of the squares `profile_cutter` hulls (`square(0.1)`).
    static let profileSquare = 0.1

    /// The depth of each compartment of `cutEqual` along Y (`ylen` in `block_cutter`).
    public var compartmentDepth: Double {
        (c.gridY * d.lGrid + d.dMagic) / Double(max(c.compartmentsY, 1)) - d.dDiv
    }

    /// The width of each compartment of `cutEqual` along X (`xlen` in `block_cutter`).
    public var compartmentWidth: Double {
        (c.gridX * d.lGrid + d.dMagic) / Double(max(c.compartmentsX, 1)) - d.dDiv
    }

    /// Whether `block_cutter` takes the partial-tab branch for tab style `tab`: Left, Center, Right
    /// or Auto, and `xlen - d_tabw > 4 * r_f2` (compartments over 53.2 mm wide). The bin's height
    /// (`zsmall`) is the caller's to check.
    public func partialTabs(tab: TabStyle) -> Bool {
        tab != .full && tab != .none && compartmentWidth - d.dTabw > 4 * d.rF2
    }

    /// Whether some compartment of the bin has a center tab narrower than itself: the bin has tabs,
    /// the compartments take the partial-tab branch, and `block_cutter`'s style is 0 in some column.
    /// That is every column with Center, and with Auto every column but the first (`x == 0`, Q29)
    /// and, when the wall has the lip (`xcutlast` needs `$style_lip == 0`), the last.
    public var centerTabs: Bool {
        guard tabsPossible, partialTabs(tab: c.tabStyle) else { return false }
        switch c.tabStyle {
        case .center: return true
        case .auto: return c.compartmentsX >= (wallLipStyle == .regular ? 3 : 2)
        default: return false
        }
    }

    /// The shallowest compartments a center tab leaves in one piece when there is more than one row
    /// (Q35): `v_cut_tab + 2 r_f2 + 0.1 - d_div`, 18.70 mm. Behind the front row `fillet_cutter(1)`
    /// is `ylen - v_cut_tab` long, so its Minkowski sum leans past the compartment's front face, by
    /// nothing at its bottom and by `2 r_f2 + 0.1` minus that length at its top
    /// (`tallCuttersAreMainPieces` explains the lean). Where the lean passes `d_div` it cuts
    /// through the divider in front; beside a center tab `fillet_cutter(3)` opens the divider too,
    /// so the tab and the divider under it come loose, as in the original. The taller the bin, the
    /// lower that band reaches, so the depth that stays whole rises with the height toward this
    /// limit and never reaches it: a sweep of 2 rows under a Center tab on unvalidated depths found
    /// loose pieces up to 15.75 mm at 4 units, 17.75 at 6, 18.4 at 12 units with the lip removed
    /// and the height kept, and 18.55 at 30 units. A Left or Right tab, or Auto in an end column,
    /// hangs on the wall.
    public static var centerTabMinimumDepth: Double {
        let d = Dimensions.standard
        let vCutTab = d.dTabh - (2 * d.rF1) / tan(d.aTab * .pi / 180)
        return vCutTab + 2 * d.rF2 + profileSquare - d.dDiv
    }

    /// Whether center tabs leave loose pieces: `centerTabs` with more than one row of compartments
    /// shallower than `centerTabMinimumDepth`. `LiteConfiguration.validated()` lowers the
    /// compartments along Y until this is false.
    public var centerTabsLeaveLoosePieces: Bool {
        centerTabs && c.compartmentsY > 1 && compartmentDepth < Self.centerTabMinimumDepth
    }

    /// Whether every tall cutter with tab style `tab` is its main piece, `fillet_cutter(0)`, in the
    /// hollow's height range, so that `.prism` builds the same solid as `.cutters`.
    ///
    /// Piece 0's profile spans the compartment's depth `0...ylen` at every height. `fillet_cutter(1)`
    /// has the profile length `l = ylen - cut`, less `v_cut_lip` in the front row, starting at `cut`
    /// (`v_cut_tab` under tabs; without them `v_cut_lip` in the back row and 0 elsewhere), so it
    /// leaves `cut` free behind it and `v_cut_lip` in front of it in the front row, nothing in the
    /// other rows. `profile_cutter(h, l, 0)` hulls `square(0.1)`s at depth 0 and `l - 2 r_f2`, so
    /// when `l < 2 r_f2 + 0.1` its Minkowski sum leans past both ends of the profile. Behind, the
    /// lean is `2 r_f2 + 0.1 - l` at every height. In front it is the same at every height while
    /// `l > 2 r_f2` (the square at depth 0 is in the hull); for a shorter `l` it grows from nothing
    /// at the bottom square to that at the top, so at the hollow's top it is at most that times
    /// `(v + r_f2 - 0.1) / (h - r_f2 / 2 - 0.2)`, `v` the hollow's top in the profile's frame
    /// (22.95 / 131.2 for the 135 mm tall bin). The piece lies inside piece 0 when each lean fits
    /// in the free depth on its side. Under tabs that needs `ylen >= v_cut_tab + 2 r_f2 + 0.1`
    /// (19.9 mm) with more than one row, while one row (`v_cut_lip` free in front) passes from
    /// 12.13 mm; without tabs every compartment in range passes. `fillet_cutter(3)`, present
    /// with partial tabs, is `ylen / 2` long and inside piece 0 whenever piece 1 is. The tall bin
    /// (135 mm, regular lip) is never `zsmall`, and `fillet_cutter(2)` and the tab notches lie near
    /// its top, far above the hollow. A shallower compartment's piece 1 leans past its front face
    /// into the divider inside the hollow, as in the original.
    public func tallCuttersAreMainPieces(tab: TabStyle) -> Bool {
        let r = d.rF2, shortest = 2 * d.rF2 + Self.profileSquare
        let vCutLip = d.dWall2 - d.dWall - d.dClear
        let vCutTab = d.dTabh - (2 * d.rF1) / tan(d.aTab * .pi / 180)
        // The hollow's top in the profile's frame: the tall bin moved down 4 * h_base, the profile
        // placed at h_base + h_bot and moved up r_f2
        let top = 2 * d.hBase + d.dClear + 4 * d.hBase - (d.hBase + d.hBot) - r
        let h = tallHeight - d.hBot
        let rising = min(1, (top + r - Self.profileSquare) / (h - r / 2 - 2 * Self.profileSquare))
        let ylen = compartmentDepth, rows = max(c.compartmentsY, 1)
        // The front row, a middle row and the back row (one row is all three)
        for row in Set([0, min(1, rows - 1), rows - 1]) {
            let first = row == 0, last = row == rows - 1
            let cut = tab == .none ? (last ? vCutLip : 0) : vCutTab
            let l = ylen - cut - (first ? vCutLip : 0)
            guard l < shortest else { continue }
            let lean = shortest - l
            // With l > 2 r_f2 the lean is under 0.1, inside v_cut_lip, and with nothing free in front
            // any lean fails, so the rising bound alone gives the same answer (no test can tell)
            let front = l - 2 * r > 0 ? lean : lean * rising
            if lean > cut || front > (first ? vCutLip : 0) { return false }
        }
        return true
    }

    /// Whether the tab style changes the part: the bin has tabs, or its compartments are too shallow
    /// for the tall cutters' tab pieces to stay inside their main piece (`tallCuttersAreMainPieces`
    /// with tabs), so the style shapes the hollow even in a bin too short for tabs.
    public var tabStyleChangesPart: Bool { tabsPossible || !tallCuttersAreMainPieces(tab: .full) }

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

    /// Whether snapping changes the storage height at this height value: `hf` (`7 * gridz` in
    /// units, plus `h_lip` with the lip removed and the height kept) is not a multiple of 7.
    public var snapChangesHeight: Bool {
        d.binHeight(c.gridZ, mode: c.heightMode, lip: c.lipStyle, snap: true)
            != d.binHeight(c.gridZ, mode: c.heightMode, lip: c.lipStyle, snap: false)
    }

    /// Whether the page's base division choices (`LiteBaseDivision`: Auto and 1) give different feet
    /// along an axis `cells` long: Auto picks the first count in 1 to 5 that makes whole feet, so it
    /// is 1 on a whole number of cells and 2 on a size that ends in a half cell.
    static func baseDivisionChangesPart(cells: Double) -> Bool {
        let d = Dimensions.standard
        return Set(LiteBaseDivision.allCases.map { d.baseSubdivisions(cells, division: Double($0.division.rawValue)) }).count > 1
    }

    /// Whether Base division X (Y) changes the part (`baseDivisionChangesPart(cells:)`).
    public var baseDivisionXChangesPart: Bool { Self.baseDivisionChangesPart(cells: c.gridX) }
    public var baseDivisionYChangesPart: Bool { Self.baseDivisionChangesPart(cells: c.gridY) }

    /// Whether Only corners changes the part. Its four holes stand `(g - 1) * l_grid + d_hole` apart
    /// along each axis. They are the feet's own holes only on a bin of one foot along each axis
    /// (`g` times the feet per cell is 1) whose holes are as far apart, `l_grid - 2 * d_hole_from_side`
    /// (both 26 mm): the 1 x 1 bin, where Auto and base division 1 give the same foot. Elsewhere the
    /// holes move or appear (sub-divided feet have none of their own, Q4).
    public var onlyCornersChangesPart: Bool {
        func cornersAreTheFoot(_ g: Double, _ division: BaseDivision) -> Bool {
            g * d.baseSubdivisions(g, division: Double(division.rawValue)) == 1
                && abs((g - 1) * d.lGrid + d.dHole - (d.lGrid - 2 * d.dHoleFromSide)) < 1e-9
        }
        return !(cornersAreTheFoot(c.gridX, c.baseDivisionX) && cornersAreTheFoot(c.gridY, c.baseDivisionY))
    }

    /// `height(20, 0)`: the storage height of the tall bin, 135 mm. No geometry case can see this
    /// value above about 41 mm (only the sizes test's 135 does): every tall bin that high has the
    /// same straight cutter section under z = 10.25, so only a much lower bin (whose tab region
    /// reaches into the hollow, as at `binHeight(6)`) changes the part.
    public var tallHeight: Double { d.binHeight(20) }

    /// The interior footprint `gx * l - 0.5005 - 2 * d_wall` by `gy * l - 0.5005 - 2 * d_wall`. The
    /// core cases see the 0.5005 (0.5 fails them). The hollows, the parts and the whole bin change by
    /// less than the tests' 0.05 mm^3 with 0.5, which is why no whole-bin case catches it: the
    /// hollow's sides are the tall cutters' faces, which lie on or just inside this footprint, so it
    /// clips the hollow only in a sliver along those faces and at the rounded corners. At `$fn = 64`
    /// the X faces lie 0.0034 mm inside it (the sphere's ring nearest its equator) and the Y faces
    /// 0.0135 mm; at the page's 45 segments the sphere has a vertex at its equator, the front faces
    /// reach the nominal edge and the footprint clips 0.00025 mm off them. On `lite_holes3`'s
    /// configuration 0.5 against 0.5005 changes hollow A by 0.014 mm^3 and the bin by 0.007 mm^3
    /// at 64 segments, and the bin by 0.088 mm^3 at 45.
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

    /// The pre-move range 6.6 to 9 is what the clip at z = 9 (before the move) and the one from
    /// z = 0 to 5 (after it) leave. That lower clip would keep anything under z = 0 after the move,
    /// but the shell starts at z = 5 (`block_wall` at `h_base`), far above 1.6 before it (Q34).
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
        geometry(fillets: Self.productionFillets, tallCut: productionTallCut)
    }
}
