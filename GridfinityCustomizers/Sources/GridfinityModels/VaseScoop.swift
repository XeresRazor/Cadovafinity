import Cadova
import Foundation
import GridfinityRebuilt

extension VaseGeometry {
    /// The ramp polygon of `block_vase_base` (lines 378 to 383) and `block_divider` (291 to
    /// 296): a 45 degree band `t` thick (measured across it) and `dRamp` long.
    func scoopProfile(thickness t: Double) -> any Geometry2D {
        let s = t / 2.0.squareRoot()
        return Polygon([[0, 0], [dRamp, dRamp], [dRamp, dRamp + s], [-s, 0]])
    }

    /// `transform_scoop` (lines 511 to 519): extrudes a profile across the bin, with the
    /// profile's x along +Y and its y up, starting `dRamp` in from the +Y edge at the height
    /// `layer * bottom_layer` (Q16), clipped to the bin's inside.
    func scooped(_ profile: any Geometry2D) -> any Geometry3D {
        vase().intersecting {
            profile.extruded(height: 2 * l * gx).translated(z: -l * gx)
                .rotated(x: 90°, z: 90°)
                .translated(y: gy * l / 2 - dRamp, z: c.layer * Double(c.bottomLayers))
        }
    }

    /// The scoop piece of `block_vase_base`. It is the literal 0.6 thick, not `nozzle` (QV2).
    func scoopRamp() -> any Geometry3D {
        scooped(scoopProfile(thickness: 0.6))
    }

    /// The scoop wall of `gridfinityVase` (lines 115 to 120): the +Y wall made solid `d_wall2`
    /// thick from z = 0.2 to `height`, clipped to the bin's inside.
    func scoopWall() -> any Geometry3D {
        vase().intersecting {
            Box([gx * l, d.dWall2, height - 0.2]).aligned(at: .center)
                .translated(y: gy * l / 2 - 0.25 - d.dWall2 / 2, z: height / 2 + 0.1)
        }
    }

    /// `block_inset_sub(x, y, ang)` (lines 432 to 437): a triangle `2x` wide pointing toward -Y,
    /// extruded `y` long along Z (centered), with its base `r_fo1 / 2` beyond the +Y face.
    func insetSub(_ x: Double, _ y: Double, _ angle: Double) -> any Geometry3D {
        Polygon([[-x, 0], [x, 0], [0, x * tan(angle * Double.pi / 180)]])
            .extruded(height: y).translated(z: -y / 2)
            .flipped(along: .y)
            .translated(y: (gy * l - 0.5) / 2 + d.rFo1 / 2)
    }

    /// `block_inset` (lines 409 to 430): a pyramid-shaped notch cut into the +Y wall from
    /// outside, kept out of the inner `2 * nozzle` of the wall. Its angle is the literal 40
    /// degrees, not the tab angle (QV4). The caller applies the scoop and inset toggles.
    func inset() -> any Geometry3D {
        let ixx = (gx * l - 0.5) / 2
        let iyy = height / 1.875
        let izz = (ixx * ixx + iyy * iyy).squareRoot() * tan(40 * Double.pi / 180)
        return insetSub(iyy, gx * l, 45).translated(x: -iyy).rotated(y: 90°)
            .intersecting {
                insetSub(ixx, height * 2, 45).rotated(y: 90°).translated(x: -iyy).rotated(y: 90°)
            }
            .subtracting {
                Box([gx * l, izz, height * 2])
                    .translated(x: -gx * l / 2, y: -(gy * l - 0.5) / 2 + d.dWall2 - 2 * c.nozzle)
                    .flipped(along: .y)
            }
    }
}
