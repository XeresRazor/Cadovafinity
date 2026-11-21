import Cadova
import Foundation

extension Dimensions {
    /// Ports OpenSCAD `profile_base`. 2D profile with X outward and Y as Z, in mm.
    public func baseProfile() -> any Geometry2D {
        Polygon([
            [0, 0],
            [0, hBase],
            [rBase, hBase],
            [rBase - rC2, hBase - rC2],
            [rBase - rC2, rC1],
            [rBase - rC2 - rC1, 0],
        ])
    }

    /// `profile_wall_sub_sub`. `innerWall` is the wall's width at its foot: `d_wall / 2` in
    /// gridfinity-rebuilt-utility.scad; gridfinity-spiral-vase.scad redefines the module with
    /// `nozzle * 2`.
    private func wallSubSub(height dh: Double, innerWall w: Double) -> any Geometry2D {
        Polygon([
            [0, 0],
            [w, 0],
            [w, dh - 1.2 - dWall2 + w],
            [dWall2 - dClear, dh - 1.2],
            [dWall2 - dClear, dh + hBase],
            [0, dh + hBase],
        ])
    }

    /// Ports OpenSCAD `profile_wall_sub`: the wall section before its top fillet, with the
    /// stacking clearance cut out. `height` is `$dh` in mm; X is inward from the outer face and
    /// Y is Z. `innerWall` is the wall's width at its foot, `dWall / 2` when nil.
    public func wallSubProfile(height dh: Double, innerWall: Double? = nil) -> any Geometry2D {
        wallSubSub(height: dh, innerWall: innerWall ?? dWall / 2)
            .subtracting {
                baseProfile()
                    .flipped(along: .x)
                    .translated(x: rBase - dClear, y: dh)
                    .offset(amount: dClear, style: .miter)
            }
    }

    /// Ports OpenSCAD `profile_wall`: the wall cross-section with stacking lip.
    /// `height` is `$dh` in mm; X is outward, Y is Z. `innerWall` is the wall's width at its
    /// foot, `dWall / 2` when nil (gridfinity-spiral-vase.scad uses `nozzle * 2`).
    public func wallProfile(height dh: Double, innerWall: Double? = nil) -> any Geometry2D {
        wallSubProfile(height: dh, innerWall: innerWall)
            .subtracting {
                // Round the top edge: remove the circle area not covered by the filleted profile.
                Circle(radius: rBase / 2)
                    .translated(y: dh + hBase - dClear * 2.0.squareRoot())
                    .subtracting {
                        wallSubProfile(height: dh, innerWall: innerWall)
                            .offset(amount: -rF1, style: .miter)
                            .offset(amount: rF1, style: .round)
                    }

                // Remove any negative geometry in edge cases.
                Rectangle([100 * lGrid, 100 * lGrid])
                    .flipped(along: .y)
            }
            .flipped(along: .x)
            .translated(x: rBase)
    }

    /// Ports OpenSCAD `profile_wall2`: lipless wall profile.
    /// `height` is `$dh` in mm; X is outward, Y is Z.
    public func lipelessWallProfile(height dh: Double) -> any Geometry2D {
        Rectangle([dWall, dh])
            .flipped(along: .x)
            .translated(x: rBase)
    }
}
