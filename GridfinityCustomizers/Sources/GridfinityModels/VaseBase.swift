import Cadova
import GridfinityRebuilt

extension VaseGeometry {
    /// `block_base_blank(o)` (lines 216 to 228): a solid foot from z = -hBase up to `dBottom`,
    /// `o` narrower than a cell. Unlike `blockBaseSolid` it is square, its top block is
    /// `dBottom` tall and `o` narrows it.
    func baseBlank(_ o: Double = 0) -> any Geometry3D {
        Union {
            Union {
                roundedSquare(length: l - o - 0.05 - 2 * d.rC2 - 2 * d.rC1, height: d.hBase, radius: d.rFo3 / 2)
                roundedSquare(length: l - o - 0.05 - 2 * d.rC2, height: d.hBase - d.rC1, radius: d.rFo2 / 2)
            }
            .convexHull()
            Union {
                roundedSquare(length: l - o - 0.05 - 2 * d.rC2, height: d.rC2, radius: d.rFo2 / 2)
                roundedSquare(length: l - o - 0.05, height: dBottom, radius: d.rFo1 / 2).flipped(along: .z)
            }
            .convexHull()
        }
        .flipped(along: .z)
    }

    /// `block_magnet_blank(o, half)` (lines 203 to 214): a cone from the magnet radius (plus
    /// `o`) at the bottom to `r_hole2 + o - 2.7` at the top, at a hole position; `half` keeps
    /// the part above z = -hBase + 0.1.
    func magnetBlank(_ o: Double = 0, half: Bool = true) -> any Geometry3D {
        let r = d.rHole2 + o
        let h = d.hBase + 0.1
        return Union {
            Cylinder(radius: r, height: d.hHole * 2).aligned(at: .centerZ)
            Cylinder(radius: r - (h - d.hHole), height: h * 2).aligned(at: .centerZ)
        }
        .convexHull()
        .subtracting {
            if half { Cylinder(radius: r * 2, height: h * 4).flipped(along: .z) }
        }
        .translated(x: d.dHole / 2, y: d.dHole / 2, z: -d.hBase + 0.1)
    }

    /// The base's magic slice (lines 172 to 174): a 0.001 mm cut through the -X wall at y = 0
    /// to 0.001, from 0.01 above the base's floor up. The original makes it `l_grid * gridx`
    /// long and `d_height + 2 * d_bottom` tall; the base is one cell ending at z = 0, so one
    /// cell's length and `hBase + 2 * dBottom` cut the same for every in-range bin (Q17).
    func baseMagicSlice() -> any Geometry3D {
        Box([0.001, l, d.hBase + dBottom * 2])
            .translated(z: -d.hBase + dBottom + 0.01)
            .rotated(z: 90°)
    }

    /// One of the base's four ribs (lines 179 to 185): two lines wide along a diagonal, from 3 mm
    /// off the center, inside `block_base_blank(nozzle * 4 - 0.1)`. Sized as the slice (Q17).
    func baseRib() -> any Geometry3D {
        Box([c.nozzle * 2, l, d.hBase + dBottom * 2])
            .translated(x: -c.nozzle, y: 3, z: -d.hBase + dBottom + 0.01)
            .rotated(z: 45°)
            .intersecting { baseBlank(c.nozzle * 4 - 0.1) }
    }

    /// `gridfinityBaseVase` (lines 156 to 201): the separate 1x1 base, a two-line shell with a
    /// floor, ribs, magnet bosses and holes, cut at z = 0, with the X cross on top unless the
    /// base style is none. It spans z = -hBase to `dBottom` (OpenSCAD's placement).
    public func base() -> any Geometry3D {
        let shell = baseBlank()
            .intersecting {
                roundedRectangle(length: l - 0.5 - 0.005, width: l - 0.5 - 0.005, height: d.hBase * 10, radius: d.rFo1 / 2 + 0.001)
                    .translated(z: -d.hBase - 1)
            }
            .subtracting {
                baseBlank(c.nozzle * 4)
                    .subtracting { Box([l * 2, l * 2, dBottom * 2]).aligned(at: .center).translated(z: -d.hBase) }
                    .translated(z: 0.01)
                baseMagicSlice()
            }
        return Union {
            Union {
                shell
                patternCircular(count: 4, baseRib())
                if c.magnetHoles { patternCircular(count: 4, magnetBlank(c.nozzle)) }
            }
            .subtracting {
                if c.magnetHoles { patternCircular(count: 4, magnetBlank(0, half: false)) }
                Box([l * 2, l * 2, d.hBase]).aligned(at: .center).translated(z: d.hBase / 2)
            }
            if c.baseStyle != .none { profileX(0.1).extruded(height: dBottom) }
        }
    }
}
