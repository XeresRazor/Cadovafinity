import Cadova
import Foundation

/// Ports OpenSCAD `block_cutter(x, y, w, h, t, s)`: the cutter of one compartment `w` by `h`
/// cells at (`x`, `y`) of `bin`, with tab style `tab` (0 full, 1 auto, 2 left, 3 center, 4 right,
/// 5 none) and scoop weight `scoop`. Placed as `block_cutter` places it: centered in X, Y from
/// `-ylen/2` to `ylen/2`, its bottom at `hBase + hBot`. `cut` and `cutEqual` move it into the bin.
///
/// OpenSCAD builds four groups of pieces in a local frame (u: depth from the back, v: height,
/// w: along the width) and rounds each with `minkowski()` and a sphere of `r_f2 - t/1000`. Here
/// each group is a union of convex polytopes, and `FilletedPieces` makes the sum in the same
/// frame, with the sphere's poles on w as OpenSCAD's. `rotate([90, 0, -90])` then maps (u, v, w)
/// to world (-w, -u, v).
public struct BlockCutter: Geometry3D {
    public let bin: BinGeometry
    public let x: Double, y: Double, w: Double, h: Double
    public let tab: Int
    public let scoop: Double
    public let filleted: Bool
    @Environment(\.segmentation) private var segmentation

    public init(bin: BinGeometry, x: Double, y: Double, w: Double, h: Double, tab: Int, scoop: Double, filleted: Bool = true) {
        self.bin = bin; self.x = x; self.y = y; self.w = w; self.h = h
        self.tab = tab; self.scoop = scoop; self.filleted = filleted
    }

    /// The values `block_cutter` derives before building (lines 306 to 327).
    struct Frame {
        let vLenTab, vLenLip, vCutTab, vCutLip, vAngTab, vAngLip: Double
        let ycutfirst, ycutlast, xcutfirst, xcutlast, zsmall: Bool
        let ylen, xlen, height, extent, tabLength, tabAngle, cut: Double
        let style: Int
        let noTab: Bool
        /// The partial-tab branch: `!zsmall && xlen - d_tabw > 4 * r_f2 && t != 0 && t != 5`.
        let partialTab: Bool
    }

    var frame: Frame {
        let d = bin.dimensions
        let gx = bin.gridX, gy = bin.gridY
        let lipOn = bin.lipStyle == .regular                      // $style_lip == 0
        let vCutLip = d.dWall2 - d.dWall - d.dClear
        let vLenLip = d.dWall2 - d.dWall + 1.2
        let vCutTab = d.dTabh - (2 * d.rF1) / tan(d.aTab * .pi / 180)
        let ycutfirst = y == 0 && lipOn
        let ycutlast = abs(y + h - gy) < 0.001 && lipOn
        let xcutfirst = x == 0 && lipOn
        let xcutlast = abs(x + w - gx) < 0.001 && lipOn
        let zsmall = (bin.height + d.hBase) / 7 < 3
        let ylen = h * (gy * d.lGrid + d.dMagic) / gy - d.dDiv
        let xlen = w * (gx * d.lGrid + d.dMagic) / gx - d.dDiv
        let noTab = zsmall || tab == 5
        return Frame(
            vLenTab: d.dTabh, vLenLip: vLenLip, vCutTab: vCutTab, vCutLip: vCutLip, vAngTab: d.aTab, vAngLip: 45,
            ycutfirst: ycutfirst, ycutlast: ycutlast, xcutfirst: xcutfirst, xcutlast: xcutlast, zsmall: zsmall,
            ylen: ylen, xlen: xlen, height: bin.height,
            extent: abs(scoop) > 0 && ycutfirst ? d.dWall2 - d.dWall - d.dClear : 0,
            tabLength: noTab ? (ycutlast ? vLenLip : 0) : d.dTabh,
            tabAngle: noTab ? (ycutlast ? 45 : 0) : d.aTab,
            cut: noTab ? (ycutlast ? vCutLip : 0) : vCutTab,
            style: (tab > 1 && tab < 5) ? tab - 3 : (x == 0 ? -1 : xcutlast ? 1 : 0),
            noTab: noTab,
            partialTab: !zsmall && xlen - d.dTabw > 4 * d.rF2 && tab != 0 && tab != 5
        )
    }

    /// The groups `fillet_cutter(3)`, `(2)`, `(1)`, `(0)`, in the local frame. Groups 3 and 2 exist
    /// only for a partial tab.
    func pieces(scoopSegments n: Int) -> [(fillet: Int, pieces: [ConvexPolytope])] {
        let d = bin.dimensions
        let f = frame
        let H = f.height - d.hBot                                  // height - h_bot
        let r = d.rF2
        func profile(_ l: Double, shift: Double = 0) -> [Vector2D] {
            d.cutterProfile(height: H, length: l, scoop: scoop, binHeight: f.height, segments: n)
                .map { $0 + Vector2D(shift, 0) }
        }
        func prisms(_ outline: [Vector2D], _ spans: [ClosedRange<Double>]) -> [ConvexPolytope] {
            spans.map { ConvexPolytope.prism(outline, z: $0) }.filter { !$0.isDegenerate }
        }
        func minus(_ pieces: [ConvexPolytope], _ cut: [HalfSpace]) -> [ConvexPolytope] {
            pieces.flatMap { $0.subtracting(halfSpaces: cut) }
        }
        let lipTriangle = d.cutterTab(height: H, tab: f.vLenLip, angle: f.vAngLip)
        /// `translate([du, 0, dw]) rotate([0, ±90, 0]) transform_main(2 * ylen) profile_cutter_tab(h, v_len_lip, 45)`.
        /// rotate([0, 90, 0]) maps (x, y, z) to (z, y, -x); rotate([0, -90, 0]) to (-z, y, x).
        func lipEndCut(positive: Bool, du: Double, dw: Double) -> [HalfSpace] {
            guard let span = d.mainExtrusion(2 * f.ylen) else { return [] }
            let prism = ConvexPolytope.prism(lipTriangle, z: span)
            let turned = positive
                ? prism.mapped({ Vector3D($0.z, $0.y, -$0.x) }, translation: Vector3D(du, 0, dw))
                : prism.mapped({ Vector3D(-$0.z, $0.y, $0.x) }, translation: Vector3D(du, 0, dw))
            return turned.halfSpaces
        }
        var groups: [(fillet: Int, pieces: [ConvexPolytope])] = []

        if f.partialTab {
            let tabCut = (f.xcutfirst && f.style == -1) || (f.xcutlast && f.style == 1) ? f.vCutLip : 0
            let spans = d.tabExtrusions(type: f.style, xlen: f.xlen, cut: tabCut)
            let end = f.xlen / 2 - r
            // fillet_cutter(3): the back half beside the tab, minus the end slots
            var p3 = prisms(profile(f.ylen / 2, shift: f.ycutlast ? f.vCutLip : 0), spans)
            if f.xcutfirst {
                p3 = minus(p3, ConvexPolytope.box(x: 0...f.ylen, y: 0...f.height, z: (end - f.vCutLip)...(end + f.vCutLip)).halfSpaces)
            }
            if f.xcutlast {
                p3 = minus(p3, ConvexPolytope.box(x: 0...f.ylen, y: 0...f.height, z: (-end - f.vCutLip)...(-end + f.vCutLip)).halfSpaces)
            }
            groups.append((3, p3))
            // fillet_cutter(2): the cutter inside the tab triangle beside the tab, minus the lip cuts
            let tabRegion = ConvexPolytope.columnHalfSpaces(d.cutterTab(height: H, tab: f.vLenTab, angle: f.vAngTab))
            var p2 = prisms(profile(f.ylen - f.extent), spans).compactMap { $0.intersecting(halfSpaces: tabRegion) }
            if f.ycutlast { p2 = minus(p2, ConvexPolytope.columnHalfSpaces(lipTriangle)) }
            if f.xcutfirst { p2 = minus(p2, lipEndCut(positive: true, du: f.ylen / 2, dw: f.xlen / 2)) }
            if f.xcutlast { p2 = minus(p2, lipEndCut(positive: false, du: f.ylen / 2, dw: -f.xlen / 2)) }
            groups.append((2, p2))
        }

        // fillet_cutter(1): under the tab, shortened at lip ends
        let mainLength = f.xlen - (f.xcutfirst ? f.vCutLip : 0) - (f.xcutlast ? f.vCutLip : 0)
        let shift = (f.xcutlast ? f.vCutLip / 2 : 0) + (f.xcutfirst ? -f.vCutLip / 2 : 0)
        let l1 = f.ylen - f.extent - f.cut - (scoop == 0 && f.ycutfirst ? f.vCutLip : 0)
        let span1 = d.mainExtrusion(mainLength).map { [($0.lowerBound + shift)...($0.upperBound + shift)] } ?? []
        groups.append((1, prisms(profile(l1, shift: f.cut), span1)))

        // fillet_cutter(0): the main cutter
        var p0 = prisms(profile(f.ylen - f.extent), d.mainExtrusion(f.xlen).map { [$0] } ?? [])
        if !(f.noTab && !f.ycutlast) {
            p0 = minus(p0, ConvexPolytope.columnHalfSpaces(d.cutterTab(height: H, tab: f.tabLength, angle: f.tabAngle)))
        }
        if !(abs(scoop) > 0) && y == 0 {
            // translate([ylen - extent, 0, 0]) mirror([1, 0, 0]) of the lip triangle (Q23: y == 0, not ycutfirst)
            p0 = minus(p0, ConvexPolytope.columnHalfSpaces(lipTriangle.map { Vector2D(f.ylen - f.extent - $0.x, $0.y) }))
        }
        if f.xcutfirst { p0 = minus(p0, lipEndCut(positive: true, du: f.ylen / 2 + 0.001, dw: f.xlen / 2 + 0.001)) }
        if f.xcutlast { p0 = minus(p0, lipEndCut(positive: false, du: f.ylen / 2 + 0.001, dw: -f.xlen / 2 + 0.001)) }
        groups.append((0, p0))
        return groups
    }

    /// The scoop circle's segment count, from the environment as OpenSCAD's `circle(scoop)` takes it.
    var scoopSegments: Int {
        let scoopRadius = max(scoop * frame.height / 2 - bin.dimensions.rF2, 0)
        return segmentation.segmentCount(circleRadius: max(scoopRadius, 0.001))
    }

    /// `translate([0, ylen/2, h_base + h_bot]) rotate([90, 0, -90])`: from the local frame to the
    /// cutter's placement.
    func placed(_ local: any Geometry3D) -> any Geometry3D {
        let d = bin.dimensions
        return local
            .rotated(x: 90°, z: -90°)
            .translated(y: frame.ylen / 2, z: d.hBase + d.hBot)
    }

    /// The pieces of one group without the Minkowski sum, placed (the raw references).
    func rawGroup(_ pieces: [ConvexPolytope]) -> any Geometry3D {
        placed(Union { for p in pieces { p.vertices.convexHull() } })
    }

    public var body: any Geometry3D {
        let d = bin.dimensions
        let groups = pieces(scoopSegments: scoopSegments)
        let filleted = self.filleted, settings = bin.fillets
        return placed(Union {
            for g in groups {
                if filleted {
                    FilletedPieces(pieces: g.pieces, radius: d.rF2 - Double(g.fillet) / 1000, settings: settings)
                } else {
                    Union { for p in g.pieces { p.vertices.convexHull() } }
                }
            }
        })
    }
}
