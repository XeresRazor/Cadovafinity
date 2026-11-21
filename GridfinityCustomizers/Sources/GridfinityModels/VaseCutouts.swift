import Cadova
import Foundation
import GridfinityRebuilt

extension VaseGeometry {
    /// `block_pinch` (lines 230 to 251): the lip's inside, shrunk by `nozzle * sqrt(2)` from the
    /// inner faces, above the level `height + h_base / 2 - r_c1` and mirrored below it, swept
    /// around the bin. Cut from the solid lip, it leaves a groove that stiffens the printed lip.
    func pinch(cornerSegments: Int? = nil) -> any Geometry3D {
        let s = -height - d.hBase / 2 + d.rC1
        let half = offsetDelta(
            Union {
                d.wallSubProfile(height: height, innerWall: innerWall)
                Rectangle([10, height + d.hBase]).flipped(along: .x)
            }
            .translated(y: s),
            -c.nozzle * 2.0.squareRoot()
        )
        .subtracting {
            Rectangle([100, 100]).aligned(at: .center).translated(y: -50)
            Rectangle(d.rC2 * 2).translated(x: d.dWall2 - c.nozzle * 2 - d.dClear * 2)
        }
        let profile = copyMirror2D(half, along: .y)
            .translated(y: -s)
            .flipped(along: .x)
            .translated(x: d.rBase)
        return sweepRounded(
            width: gx * l - 2 * d.rBase - 0.5 - 0.001, height: gy * l - 2 * d.rBase - 0.5 - 0.001,
            profile: profile, cornerSegments: cornerSegments
        )
    }

    /// `profile_x(x_f)` (lines 526 to 539): a half-cell square less four rounded squares turned
    /// 45 degrees, which leaves an X whose arms are two lines wide.
    func profileX(_ xf: Double = 3) -> any Geometry2D {
        Rectangle([xL, xL]).aligned(at: .center)
            .subtracting {
                vasePatternCircular2D(
                    count: 4,
                    SquareMinkowskiCircle(side: xL, radius: xf)
                        .translated(x: xf, y: xf)
                        .rotated(45°)
                        .translated(y: c.nozzle * 2.0.squareRoot())
                )
            }
    }

    /// `block_x_sub` (lines 550 to 554): the X grown by 0.05 (`offset(0.05)` is a round
    /// offset), through the floor and as far below it.
    func cutoutX() -> any Geometry3D {
        let h = dBottom * 2 + 0.01
        return profileX().offset(amount: 0.05, style: .round).extruded(height: h).translated(z: -h / 2)
    }

    /// `block_x` (lines 541 to 548): an X cutout under each cell that `hasCutout` selects.
    func cutouts() -> any Geometry3D {
        Union {
            for i in 1...c.gridX {
                for j in 1...c.gridY {
                    if hasCutout(i, j) {
                        cutoutX().translated(x: Double(i - 1) * l, y: Double(j - 1) * l)
                    }
                }
            }
        }
        .translated(x: -(gx - 1) * l / 2, y: -(gy - 1) * l / 2)
    }
}

/// `minkowski() { square([side, side]); circle(radius); }`, built exactly: the hull of
/// OpenSCAD's circle polygon (a vertex at angle 0, vertices on the radius) placed at the four
/// corners of the square. A round offset would move the edges by the full radius where the
/// polygon's edges sit at its apothem.
struct SquareMinkowskiCircle: Geometry2D {
    let side: Double
    let radius: Double
    @Environment(\.segmentation) private var segmentation

    var body: any Geometry2D {
        let n = segmentation.segmentCount(circleRadius: radius)
        let disk = (0..<n).map { k in
            let a = Angle(degrees: 360 * Double(k) / Double(n))
            return Vector2D(radius * cos(a), radius * sin(a))
        }
        let corners: [Vector2D] = [[0, 0], [side, 0], [side, side], [0, side]]
        return Union {
            for corner in corners {
                Polygon(disk).translated(corner)
            }
        }
        .convexHull()
    }
}
