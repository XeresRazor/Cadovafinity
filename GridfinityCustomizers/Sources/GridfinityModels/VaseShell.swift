import Cadova
import GridfinityRebuilt

extension VaseGeometry {
    /// `block_vase(h)` (lines 521 to 524): the bin's inside, `nozzle / 2` in from the outer
    /// face, from z = -0.1 up to `h - 0.1`. Most features are clipped to it.
    func vase(height h: Double? = nil) -> any Geometry3D {
        roundedRectangle(
            length: gx * l - 0.5 - c.nozzle, width: gy * l - 0.5 - c.nozzle,
            height: h ?? height * 2, radius: d.rBase + 0.01 - c.nozzle / 2
        )
        .translated(z: -0.1)
    }

    /// The wall section of `block_vase_base` (lines 362 to 365): `profile_wall` with the vase's
    /// inner wall of two lines (Q15), or the lipless `profile_wall2`, which keeps `d_wall` (QV5).
    func wallSection() -> any Geometry2D {
        c.lip ? d.wallProfile(height: height, innerWall: innerWall) : d.lipelessWallProfile(height: height)
    }

    /// The magic slice of `block_vase_base` (lines 369 to 372): a 0.001 mm cut through the +X
    /// wall at y = 0 to 0.001, from 0.001 above the floor up. It opens the wall's ring, so the
    /// slicer's single vase-mode perimeter runs out along the wall and back, printing it twice.
    func binMagicSlice() -> any Geometry3D {
        Box([0.001, l * gx, height + dBottom * 2])
            .translated(z: dBottom + 0.001)
            .flipped(along: .y)
            .rotated(z: 90°)
    }

    /// The floor and wall of `block_vase_base` (lines 356 to 373) from z = 0, with the magic
    /// slice cut out. `block_bottom` and `block_wall` add `h_base` (and 0.1) themselves; the
    /// vase moves them back down.
    func shell(cornerSegments: Int? = nil) -> any Geometry3D {
        Union {
            d.blockBottom(height: dBottom, gridX: gx, gridY: gy).translated(z: -d.hBase - 0.1)
            d.blockWall(gridX: gx, gridY: gy, profile: wallSection(), cornerSegments: cornerSegments)
                .translated(z: -d.hBase)
        }
        .subtracting { binMagicSlice() }
    }
}
