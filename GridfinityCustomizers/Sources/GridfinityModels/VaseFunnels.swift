import Cadova
import GridfinityRebuilt

extension VaseGeometry {
    /// `profile_tabscoop(m)` (lines 466 to 468): a tetrahedron with its base triangle in
    /// z = 0, from (size / 2, 0) and (-size / 2, 0) to (0, -size), and its apex `size` above the origin.
    func tabScoopPrism(_ size: Double) -> any Geometry3D {
        let points: [Vector3D] = [[size / 2, 0, 0], [0, -size, 0], [-size / 2, 0, 0], [0, 0, size]]
        // OpenSCAD's faces [[0,2,1],[1,2,3],[0,1,3],[0,3,2]] run clockwise seen from outside;
        // Cadova's run counterclockwise, so each face is reversed.
        let faces: [[Int]] = [[1, 2, 0], [3, 2, 1], [3, 1, 0], [2, 3, 0]]
        return Mesh(faces: faces, name: "GridfinityModels.VaseTabScoop", cacheParameters: size) { points[$0] }
    }

    /// `block_tabscoop(a, b, c, d)` (lines 470 to 483): the tetrahedron of size `a` under the
    /// tab, trimmed at the tab's back (`c` moves that cut) and, for `d >= 0`, above the tab
    /// (`d` moves that cut), then moved `b` along +Y. Both cutting blocks use the file's `m`,
    /// not `a` (QV3).
    func tabScoop(_ a: Double, _ b: Double = 0, _ cc: Double = 0, _ dd: Double = -1) -> any Geometry3D {
        tabScoopPrism(a)
            .translated(z: -tabRise * 2 + height + 2.1)
            .subtracting {
                Box([gx * l, m - tabRun + 0.005 + cc, height * 20]).translated(x: -gx * l / 2, y: -m, z: -m)
                if dd >= 0 {
                    Box([gx * l, gy * l, m]).aligned(at: .center)
                        .translated(z: -tabRise + height + m / 2 + dd + 2.1)
                }
            }
            .translated(y: tabRun - l * gy / 2 + 0.25 + b)
    }

    /// `block_funnel_inside` (lines 337 to 342): the funnel's hollow.
    func funnelInside() -> any Geometry3D {
        tabScoop(m - c.nozzle * 3 * 2.0.squareRoot(), 0.003, c.nozzle * 2, 0.01)
            .intersecting { blockTab(0.1) }
    }

    /// `block_funnel_outside` (lines 344 to 352): the funnel's skin.
    func funnelOutside() -> any Geometry3D {
        tabScoop(m, 0, 0, 0)
            .subtracting { tabScoop(m - c.nozzle * 4 * 2.0.squareRoot(), 0.003, c.nozzle * 2, -1) }
            .intersecting { blockTab(-c.nozzle * 2.0.squareRoot() / 2) }
    }

    /// Whether the bin gets funnels with the toggle on, the gates of lines 122, 136 and 331
    /// without it: funnels need room (`me > 6`), more than 3 in `gridz` (the raw value, as the
    /// original) and tabs (the tab style the bin gets, not None).
    public var funnelsPossible: Bool { me > 6 && c.gridZ > 3 && tabStyle != .none }

    /// Whether the bin gets funnels: `funnelsPossible` and the toggle.
    var funnelsActive: Bool { funnelsPossible && c.funnel }

    /// The funnel count of lines 123 and 137.
    var funnelCount: Int { tabStyle == .continuous ? (c.compartments > 1 ? c.compartments : c.gridX) : 1 }

    /// The funnel placement of lines 123 to 125 and 137 to 139: `pattern_linear` of
    /// `transform_funnel`, which is `transform_style` (its `render()` has no port). The caller
    /// checks `funnelsActive`.
    func funnelPattern(_ funnel: any Geometry3D) -> any Geometry3D {
        let n = funnelCount
        return patternLinear(x: n, y: 1, spacingX: (gx * l - d.rFo1) / Double(n), styled(funnel))
    }
}
