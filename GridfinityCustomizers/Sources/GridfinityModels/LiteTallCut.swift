import Cadova
import GridfinityRebuilt

/// The tall bin's compartment cutters between z = `z.lowerBound` and `z.upperBound`, where each is
/// a straight prism, built as an extruded outline instead of the cutters' hulls (Q33).
///
/// In that range each cutter of `cutEqual(countX, countY, tab, 0)` in `bin` is its main piece,
/// `fillet_cutter(0)`: the rectangle `xlen - 2 r_f2` by `ylen - 2 r_f2` grown by OpenSCAD's sphere
/// of radius `r_f2`. Its section is that rectangle plus the sphere's shadow on the XY plane. In
/// `block_cutter`'s frame the sphere has its poles on local w, and `rotate([90, 0, -90])` maps local
/// (u, v, w) to world (-w, -u, v), so the shadow is the hull of `(-z, -x)` over the sphere's
/// vertices. The sphere's segment count is `bin.fillets.segments`, or the environment's for `r_f2`,
/// as `FilletedPieces` takes it. `z` is in the lite bin's frame, so the caller does not move it.
/// Valid only inside the straight part: above the bottom fillet (z = -7.2 for the tall bin moved
/// down `4 * h_base`) and under the tabs.
public struct TallCutterSection: Geometry3D {
    public let bin: BinGeometry
    public let countX: Int
    public let countY: Int
    public let z: ClosedRange<Double>
    @Environment(\.segmentation) private var segmentation

    public init(bin: BinGeometry, countX: Int, countY: Int, z: ClosedRange<Double>) {
        self.bin = bin; self.countX = countX; self.countY = countY; self.z = z
    }

    public var body: any Geometry3D {
        let d = bin.dimensions, r = d.rF2
        let n = bin.fillets.segments ?? segmentation.segmentCount(circleRadius: r)
        let shadow = convexHull2D(openSCADSphereVertices(radius: r, segments: n).map { Vector2D(-$0.z, -$0.x) })
        let w = bin.gridX / Double(countX), h = bin.gridY / Double(countY)
        // xlen and ylen of block_cutter for a w by h compartment
        let xlen = w * (bin.gridX * d.lGrid + d.dMagic) / bin.gridX - d.dDiv
        let ylen = h * (bin.gridY * d.lGrid + d.dMagic) / bin.gridY - d.dDiv
        let hx = xlen / 2 - r, hy = ylen / 2 - r
        let corners: [Vector2D] = [[-hx, -hy], [hx, -hy], [hx, hy], [-hx, hy]]
        let outline = convexHull2D(corners.flatMap { corner in shadow.map { corner + $0 } })
        let prism = Polygon(outline).extruded(height: z.upperBound - z.lowerBound)
        return Union {
            for i in 0..<countX {
                for j in 0..<countY {
                    // placed() lifts to the block top; undo it and put the prism at z
                    bin.placed(x: Double(i) * w, y: Double(j) * h, w: w, h: h, prism)
                        .translated(z: z.lowerBound - (bin.height + d.hBase))
                }
            }
        }
    }
}
