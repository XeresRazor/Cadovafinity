import Cadova
import GridfinityRebuilt

extension VaseGeometry {
    /// `gridfinityVase` (lines 102 to 154): the bin as one solid for a slicer's vase mode, from
    /// z = 0 (from `layer + 0.01` without bottom layers). `block_tabsupport` (lines 131 to 133)
    /// only runs for fewer than one compartment and is not ported (Q13).
    ///
    /// The order follows the original: the magic slice is cut from the floor and wall only
    /// (inside `shell`), the scoop ramp and tab solids are added before the tab cutter, and the
    /// scoop wall, funnels and dividers after it.
    public func bin(cornerSegments: Int? = nil) -> any Geometry3D {
        let tabs = tabStyle != .none
        return Union {
            Union {
                shell(cornerSegments: cornerSegments)
                if c.scoop { scoopRamp() }
                if tabs { tabSolids() }
            }
            .subtracting { if tabs { tabCutter() } }
            if c.scoop { scoopWall() }
            if funnelsActive { funnelPattern(funnelOutside()) }
            if c.compartments > 1 {
                patternLinear(x: c.compartments - 1, y: 1, spacingX: spacing, divider())
            }
        }
        .subtracting {
            if funnelsActive { funnelPattern(funnelInside()) }
            if !c.lip {
                Box([gx * l, gy * l, height]).aligned(at: .center).translated(z: 1.5 * height)
            }
            cutouts()
            if c.scoop && c.inset { inset() }
            if c.pinch { pinch(cornerSegments: cornerSegments) }
            if c.bottomLayers <= 0 {
                Box([gx * l * 10, gy * l * 10, 100]).aligned(at: .center).translated(z: -50 + c.layer + 0.01)
            }
        }
    }
}
