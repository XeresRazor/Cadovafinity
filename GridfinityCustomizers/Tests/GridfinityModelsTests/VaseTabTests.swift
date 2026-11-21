import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityModels

struct VaseTabTests {
    let refs = VaseReference.refs

    @Test(arguments: (0..<6).map { "m_tab_cutter_s\($0)" })
    func `the tab cutter matches OpenSCAD for every style`(_ name: String) async throws {
        let g = VaseGeometry(try VaseReference.configuration(name))
        try await expectMatchesReference(name, g.tabCutter(), references: refs)
    }

    @Test(arguments: ["m_tab_solids_s2", "m_tab_solids_s0_tab36"])
    func `the tab solids match OpenSCAD`(_ name: String) async throws {
        let g = VaseGeometry(try VaseReference.configuration(name))
        try await expectMatchesReference(name, g.tabSolids(), references: refs)
    }

    @Test func `block_tab matches OpenSCAD`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_block_tab"))
        try await expectMatchesReference("m_block_tab", g.blockTab(0.1), references: refs)
    }

    @Test func `tabs stand against the -Y wall`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_tab_solids_s2"))
        let m = try await measure(g.tabSolids())
        // The wedge reaches from the outer face (clipped to block_vase) in to y = tabRun - 21 + 0.25.
        #expect(m.max.y < -8 && m.min.y < -20)
        // Its top edge, height + 2.1 at y = -20.75, is clipped by block_vase's face nozzle / 2
        // further in, where the 40 degree slope has dropped by nozzle / 2 * tan(a_tab).
        let top = g.height + 2.1 - g.c.nozzle / 2 * g.tabRise / g.tabRun
        #expect(abs(m.max.z - top) < 0.05)
        #expect(m.max.z < g.height + 2.1 - 0.2)
    }

    @Test func `tab length and copies follow the style`() throws {
        var c = VaseConfiguration()
        c.gridX = 3; c.compartments = 2
        c.tabStyle = .continuous
        #expect(VaseGeometry(c).tabCopies == 1 && abs(VaseGeometry(c).tabLength - (126 - 0.5 - 8.5)) < 1e-9)
        c.tabStyle = .broken
        #expect(VaseGeometry(c).tabCopies == 2 && abs(VaseGeometry(c).tabLength - (63 - 0.5 - 8.5)) < 1e-9)
        c.tabStyle = .center
        #expect(VaseGeometry(c).tabLength == 42)
    }
}
