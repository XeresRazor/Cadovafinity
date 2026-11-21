import Testing
import Foundation
import Cadova
import GridfinityTestSupport
@testable import GridfinityRebuilt

struct MinkowskiTests {
    let refs = ReferenceSet.containing()

    static func square(_ x: Double, _ y: Double) -> [Vector2D] {
        [[x, y], [x + 0.1, y], [x + 0.1, y + 0.1], [x, y + 0.1]]
    }

    /// `spike_outline()`: hull of three 0.1 squares and the lower right quarter of circle(9.7) at (6, 12.5).
    static func outline(segments: Int = 64) -> [Vector2D] {
        let center = Vector2D(6, 12.5)
        var arc = openSCADCirclePoints(radius: 9.7, count: segments).map { $0 + center }
        arc = clipped(arc, to: HalfPlane(normal: [-1, 0], offset: -center.x))   // x >= 6
        arc = clipped(arc, to: HalfPlane(normal: [0, 1], offset: center.y))     // y <= 12.5
        return convexHull2D(square(2.8, 2.8) + square(2.8, 33.4) + square(14, 33.4) + arc)
    }

    static var scoopPiece: ConvexPolytope { .prism(outline(), z: -7...7) }

    /// offset(delta = r_f2) of the tab triangle, counterclockwise.
    static var tabTriangle: [Vector2D] {
        let k = 15.85 * tan(36 * Double.pi / 180)
        return offsetMitered([[0, 34.8 - k], [15.85, 34.8], [0, 34.8]], by: 2.8)
    }

    static var tabPieces: [ConvexPolytope] {
        scoopPiece.subtracting(halfSpaces: ConvexPolytope.columnHalfSpaces(tabTriangle))
    }

    /// spike_cut3d's cut: the lip triangle prism, rotate([0, 90, 0]) maps (x, y, z) to (z, y, -x).
    static var cut3dPieces: [ConvexPolytope] {
        let lip = offsetMitered([[0, 31.3], [3.5, 34.8], [0, 34.8]], by: 2.8)
        let prism = ConvexPolytope.prism(lip, z: -20...20)
            .mapped({ Vector3D($0.z, $0.y, -$0.x) }, translation: Vector3D(10, 0, 7))
        return scoopPiece.subtracting(halfSpaces: prism.halfSpaces)
    }

    /// (case, pieces, sphere radius), shared with FilletSpikeTests.
    static var cases: [(String, [ConvexPolytope], Double)] {
        [("spike_scoop", [scoopPiece], 2.8), ("spike_tab", tabPieces, 2.8), ("spike_cut3d", cut3dPieces, 2.8 - 0.001)]
    }

    @Test func `OpenSCAD's sphere points give OpenSCAD's sphere`() async throws {
        try await expectMatchesReference("spike_sphere", openSCADSphereVertices(radius: 2.8, segments: 64).convexHull(), references: refs)
    }

    @Test func `the decomposition of a profile minus the tab triangle matches OpenSCAD`() async throws {
        try await expectMatchesReference("spike_tab_raw", Union(Self.tabPieces.map { $0.vertices.convexHull() }), references: refs)
    }

    @Test func `exact Minkowski sums match OpenSCAD`() async throws {
        for (name, pieces, radius) in Self.cases {
            let sum = minkowskiSum(pieces, sphereRadius: radius, segments: 64)
            try await expectMatchesReference(name, sum, references: refs)
            // A hull that folds (inverted triangles) gives a negative symmetric difference, which
            // the upper limit alone accepts. The hull of every pairwise vertex sum, unfiltered,
            // folds on these cases and gives -0.003 to -10.1 mm^3; a valid sum measures about 1e-6.
            let v = try await symmetricDifferenceVolume(sum, against: refs.stlURL(name))
            #expect(v >= -1e-3, "\(name): symmetric difference \(v) mm^3 is negative: the hull is not a valid solid")
        }
    }

    @Test func `polytope basics`() {
        let box = ConvexPolytope.box(x: 0...2, y: 0...3, z: 0...4)
        #expect(box.vertices.count == 8 && !box.isDegenerate)
        // A cut that misses leaves the box whole; a slab cut through the middle leaves two pieces.
        #expect(box.subtracting(halfSpaces: ConvexPolytope.box(x: 5...6, y: 0...1, z: 0...1).halfSpaces).count == 1)
        let slab = ConvexPolytope.box(x: 0.5...1.5, y: -1...4, z: -1...5)
        let pieces = box.subtracting(halfSpaces: slab.halfSpaces)
        #expect(pieces.count == 2)
        #expect(pieces.allSatisfy { p in p.vertices.allSatisfy { $0.x <= 0.5 + 1e-9 || $0.x >= 1.5 - 1e-9 } })
        // Subtracting nothing returns the polytope itself.
        #expect(box.subtracting(halfSpaces: []).count == 1)
        // Two touching halves have a flat intersection.
        #expect(box.intersecting(halfSpaces: ConvexPolytope.box(x: 2...3, y: 0...3, z: 0...4).halfSpaces) == nil)
    }
}
