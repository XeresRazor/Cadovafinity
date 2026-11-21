import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityModels

struct VaseScoopTests {
    let refs = VaseReference.refs

    @Test(arguments: ["m_scoop_ramp", "m_scoop_ramp_2x2_bottom0"])
    func `the scoop ramp matches OpenSCAD`(_ name: String) async throws {
        let g = VaseGeometry(try VaseReference.configuration(name))
        try await expectMatchesReference(name, g.scoopRamp(), references: refs)
    }

    @Test func `the scoop wall matches OpenSCAD`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_scoop_wall"))
        try await expectMatchesReference("m_scoop_wall", g.scoopWall(), references: refs)
    }

    @Test(arguments: ["m_inset", "m_inset_3x2"])
    func `the front inset matches OpenSCAD`(_ name: String) async throws {
        let g = VaseGeometry(try VaseReference.configuration(name))
        try await expectMatchesReference(name, g.inset(), references: refs)
    }

    @Test(arguments: ["m_scoop_ramp", "m_scoop_ramp_2x2_bottom0"])
    func `the ramp rises from the floor layers toward the +Y wall`(_ name: String) async throws {
        let g = VaseGeometry(try VaseReference.configuration(name))
        let m = try await measure(g.scoopRamp())
        // It lies in the +Y half and reaches the +Y face of block_vase, nozzle / 2 in from the outer face.
        #expect(m.min.y > 0)
        let face: Double = g.gy * 21 - 0.25 - g.c.nozzle / 2
        #expect(abs(m.max.y - face) < 0.05)
        // It starts at layer * bottom_layer: 0 with bottom_layer = 0 (Q16), not d_bottom.
        let start: Double = g.c.layer * Double(g.c.bottomLayers)
        #expect(abs(m.min.z - start) < 1e-6)
    }
}
