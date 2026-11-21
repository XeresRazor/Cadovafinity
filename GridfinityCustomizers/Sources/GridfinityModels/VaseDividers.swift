import Cadova
import Foundation
import GridfinityRebuilt

extension VaseGeometry {
    /// `block_divider_edgecut` (lines 322 to 328): the wall's inner shape (`profile_wall_sub`
    /// grown by 0.1 with sharp corners) along the -Y wall, 100 mm long across X.
    func dividerEdgeCut() -> any Geometry3D {
        offsetDelta(d.wallSubProfile(height: height, innerWall: innerWall), 0.1)
            .extruded(height: 100)
            .rotated(x: 90°, z: 90°)
            .translated(x: -50, y: -gy * l / 2 + 0.25)
    }

    /// The divider's scoop clearance (lines 290 to 296): `scoopProfile(thickness: nozzle)` with
    /// each edge moved 0.1 outward (`offset(delta = 0.1)`), its corners computed from the edge
    /// lines. A clipping offset rounds its result to about 1e-8 mm; at nozzle 0.4 the
    /// clearance's lower edge lies on the scoop ramp's (0.4 / sqrt(2) + 0.1 * sqrt(2) =
    /// 0.6 / sqrt(2)), and that rounding left a gap between the plate and the ramp that opened
    /// every compartment into the next. OpenSCAD's plate joins the ramp.
    func scoopClearanceProfile(delta e: Double = 0.1) -> any Geometry2D {
        let s = c.nozzle / 2.0.squareRoot(), r = 2.0.squareRoot()
        return Polygon([
            [-e + e * r, -e],
            [dRamp + e, dRamp + e - e * r],
            [dRamp + e, dRamp + e + s + e * r],
            [-e - s - e * r, -e],
        ])
    }

    /// The length of a divider slab (line 306): from y = 0 to `nozzle` short of the outer face.
    var slabLength: Double { gy * l / 2 - 0.25 - c.nozzle }

    /// The slabs of `block_divider`'s loop (lines 301 to 312). OpenSCAD's `i` runs from 0 to
    /// `(d_height - d_bottom) / layer` and makes slabs `k = 2i` and `2i + 1`; slab `k` exists
    /// when `k * layer < d_height - layer / 2 - d_bottom - 0.1`.
    var slabIndices: [Int] {
        let last = Int(((height - dBottom) / c.layer).rounded(.down))
        guard last >= 0 else { return [] }
        return (0...(2 * last + 1)).filter { k in
            Double(k) * c.layer < height - c.layer / 2 - dBottom - 0.1
        }
    }

    /// Slab `k` (lines 303 to 310): one layer tall from z = dBottom + k * layer, on the -Y half
    /// for even `k` and on the +Y half for odd `k`.
    func slab(_ k: Int) -> any Geometry3D {
        let s = Box([c.nozzle * 2 - 0.01, slabLength, c.layer]).aligned(at: .center)
            .translated(y: slabLength / 2, z: c.layer / 2 + dBottom + Double(k) * c.layer)
        return k.isMultiple(of: 2) ? s.flipped(along: .y) : s
    }

    /// `block_divider` (lines 265 to 320): a plate two lines thick at x = 0, clear of both
    /// walls, the tab and the scoop, plus the layer slabs that tie it to one wall per layer.
    /// Alone the plate would be an island in every layer; each slab joins it to one wall, so
    /// each layer's section is one outline the single vase-mode perimeter can trace.
    func divider() -> any Geometry3D {
        let plate = vase().translated(z: 0.1)
            .intersecting { Box([c.nozzle * 2, gy * l, height * 2]).aligned(at: .center) }
            .subtracting {
                if tabStyle == .continuous { blockTab(0.1) } else { dividerEdgeCut() }
                // Clearance at the -Y wall
                Box([gx * l, c.nozzle * 2 + 0.1, height * 2]).translated(x: -gx * l / 2, y: -(gy * l / 2 - 0.25))
                // Clearance at the +Y wall: the scoop wall's thickness, or the wall's shape
                if c.scoop {
                    Box([gx * l, d.dWall2 + 0.1, height * 2])
                        .translated(x: -gx * l / 2, y: -(gy * l / 2 - 0.25))
                        .flipped(along: .y)
                } else {
                    dividerEdgeCut().flipped(along: .y)
                }
                // Clearance from the scoop ramp
                if c.scoop { scooped(scoopClearanceProfile()) }
            }
        let slabs = Union {
            for k in slabIndices { slab(k) }
        }
        .subtracting { if tabStyle == .continuous { tabCutter() } }
        return Union {
            plate
            slabs
        }
    }
}
