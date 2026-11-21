import Cadova
import Foundation

extension BinGeometry {
    /// Ports OpenSCAD `cut(x, y, w, h, t, s)`: one compartment cutter at (x, y), w by h cells, in the
    /// bin's placement. The values are clamped as `clp` does; the width and depth clamp against the
    /// unclamped `x` and `y`, as in OpenSCAD.
    public func cut(x: Double, y: Double, w: Double = 1, h: Double = 1, tab: Int = 1, scoop: Double = 1) -> any Geometry3D {
        let cutter = BlockCutter(
            bin: self,
            x: clamp(x, 0, gridX), y: clamp(y, 0, gridY),
            w: clamp(w, 0, gridX - x), h: clamp(h, 0, gridY - y),
            tab: tab, scoop: scoop
        )
        return placed(x: x, y: y, w: w, h: h, cutter).translated(z: -height - dimensions.hBase)
    }

    /// Ports OpenSCAD `cutEqual(n_divx, n_divy, style_tab, scoop_weight)`: `countX` by `countY`
    /// equal compartments over the whole bin.
    public func cutEqual(countX nx: Int, countY ny: Int, tab: Int = 1, scoop: Double = 1) -> any Geometry3D {
        precondition(nx >= 1 && ny >= 1, "cutEqual needs at least one compartment per axis")
        return Union {
            for i in 1...nx {
                for j in 1...ny {
                    cut(x: Double(i - 1) * gridX / Double(nx), y: Double(j - 1) * gridY / Double(ny),
                        w: gridX / Double(nx), h: gridY / Double(ny), tab: tab, scoop: scoop)
                }
            }
        }
    }

    /// Ports OpenSCAD `cutCylinders`: a recess `depth` deep over the interior and a `countX` by
    /// `countY` grid of cylinders, `diameter` wide and `2 * cylinderHeight` long, centered on the
    /// recess floor. `orientation` 0 lays them along X, 1 along Y, 2 stands them up. The cylinders
    /// are not clipped; as part of `shell(cutting:)` they cut only the bottom block, not the wall.
    public func cutCylinders(countX nx: Int, countY ny: Int, diameter: Double, cylinderHeight ch: Double,
                             depth: Double, orientation: Int) -> any Geometry3D {
        let d = dimensions
        let gridXmm = gridX * d.lGrid, gridYmm = gridY * d.lGrid
        let cylinder = Cylinder(radius: diameter / 2, height: ch * 2).aligned(at: .centerZ)
        let turned: any Geometry3D = switch orientation {
        case 0: cylinder.rotated(y: 90°)
        case 1: cylinder.rotated(x: 90°)
        default: cylinder
        }
        return placed(x: 0, y: 0, w: gridX, h: gridY, Union {
            // OpenSCAD's zero-height linear_extrude for a zero depth is empty.
            if depth > 0 {
                roundedRectangle(length: gridXmm - d.dWall * 2, width: gridYmm - d.dWall * 2,
                                 height: depth * 2, radius: d.rBase)
            }
            // The spacing uses the literal 2 of the original, not its unused `padding`.
            patternLinear(x: Double(nx), y: Double(ny),
                          spacingX: (gridXmm - 2) / Double(nx), spacingY: (gridYmm - 2) / Double(ny), turned)
        }
        .translated(z: -depth))
    }
}
