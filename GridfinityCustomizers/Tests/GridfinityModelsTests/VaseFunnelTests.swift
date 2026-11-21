import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityModels

struct VaseFunnelTests {
    let refs = VaseReference.refs

    @Test func `the tab scoop tetrahedron matches OpenSCAD`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_tabscoop"))
        try await expectMatchesReference("m_tabscoop", g.tabScoopPrism(g.m), references: refs)
    }

    @Test(arguments: ["m_funnel_out_2x1_s0", "m_funnel_out_3x1_s2"])
    func `the funnel skin matches OpenSCAD`(_ name: String) async throws {
        let g = VaseGeometry(try VaseReference.configuration(name))
        #expect(g.funnelsActive)
        try await expectMatchesReference(name, g.funnelPattern(g.funnelOutside()), references: refs)
    }

    @Test(arguments: ["m_funnel_in_2x1_s0", "m_funnel_in_3x1_s2"])
    func `the funnel hollow matches OpenSCAD`(_ name: String) async throws {
        let g = VaseGeometry(try VaseReference.configuration(name))
        #expect(g.funnelsActive)
        try await expectMatchesReference(name, g.funnelPattern(g.funnelInside()), references: refs)
    }

    @Test func `the tetrahedron has the volume of m cubed over six`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_tabscoop"))
        let v = try await measure(g.tabScoopPrism(g.m)).volume
        #expect(abs(v - g.m * g.m * g.m / 6) < 1e-6 * v)
    }

    @Test func `the default bin has no funnels`() {
        // me = 20.75 - 2.4 - 8.5 - 16.7 < 6
        #expect(!VaseGeometry(VaseConfiguration()).funnelsActive)
    }
}
