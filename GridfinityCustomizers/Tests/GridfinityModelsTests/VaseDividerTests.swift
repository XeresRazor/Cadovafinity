import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityModels

struct VaseDividerTests {
    let refs = VaseReference.refs

    @Test(arguments: ["m_divider", "m_divider_broken_noscoop", "m_divider_nozzle04", "m_divider_layer025"])
    func `the divider matches OpenSCAD`(_ name: String) async throws {
        let g = VaseGeometry(try VaseReference.configuration(name))
        try await expectMatchesReference(name, g.divider(), references: refs)
    }

    @Test func `the divider edge cut matches OpenSCAD`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_divider_edgecut"))
        try await expectMatchesReference("m_divider_edgecut", g.dividerEdgeCut(), references: refs)
    }

    @Test(arguments: ["m_divider", "m_divider_layer025"])
    func `the divider sections match OpenSCAD layer by layer`(_ name: String) async throws {
        let g = VaseGeometry(try VaseReference.configuration(name))
        try await expectSectionsMatchReference(name, g.divider(), references: refs)
    }

    @Test func `slabs alternate sides layer by layer`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_divider"))
        let probes = [SectionProbe(axis: "x", at: -19.5, from: -3, to: 3), SectionProbe(axis: "x", at: 17.854, from: -3, to: 3)]
        let even = try await measureSection(g.divider(), atZ: g.dBottom + 26.5 * g.configuration.layer, probes: probes)
        let odd = try await measureSection(g.divider(), atZ: g.dBottom + 27.5 * g.configuration.layer, probes: probes)
        let w = 2 * g.configuration.nozzle - 0.01
        #expect(abs((even.probes[0].length ?? .nan) - w) < 1e-3 && abs(even.probes[1].length ?? .nan) < 1e-3)
        #expect(abs(odd.probes[0].length ?? .nan) < 1e-3 && abs((odd.probes[1].length ?? .nan) - w) < 1e-3)
    }

    @Test func `the slab count follows the height and the layer`() throws {
        let g = VaseGeometry(VaseConfiguration())
        // k * 0.35 < 37 - 0.175 - 1.05 - 0.1 gives k up to 101
        #expect(g.slabIndices == Array(0...101))
        // With layer 0.25 the limit is 0.025 above slab 144 (k * 0.25 < 36.025), so the 0.1
        // margin decides whether slab 144 exists; m_divider_layer025's sections show it does.
        let thin = VaseGeometry(try VaseReference.configuration("m_divider_layer025"))
        #expect(thin.slabIndices == Array(0...144))
    }
}
