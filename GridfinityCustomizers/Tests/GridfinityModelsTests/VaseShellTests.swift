import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityModels

struct VaseShellTests {
    let refs = VaseReference.refs

    @Test func `block_vase matches OpenSCAD`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_vase"))
        try await expectMatchesReference("m_vase", g.vase(), references: refs)
    }

    @Test(arguments: ["m_shell", "m_shell_nolip", "m_shell_2x3_nozzle04"])
    func `the shell matches OpenSCAD, magic slice included`(_ name: String) async throws {
        let shell = VaseGeometry(try VaseReference.configuration(name)).shell(cornerSegments: 16)
        try await expectMatchesReference(name, shell, references: refs)
        try await expectSectionsMatchReference(name, shell, references: refs)
    }

    @Test func `the magic slice opens the wall ring just above the floor`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_shell"))
        let shell = g.shell(cornerSegments: 16)
        let probe = SectionProbe(axis: "x", at: 0.0005, from: 15, to: 25)
        let below = try await measureSection(shell, atZ: g.dBottom + 0.0005, probes: [probe])
        let above = try await measureSection(shell, atZ: g.dBottom + 0.0015, probes: [probe])
        #expect(below.loops == 2 && above.loops == 1)
        #expect(abs((below.probes[0].length ?? .nan) - g.innerWall) < 1e-3)
        #expect(abs(above.probes[0].length ?? .nan) < 1e-3)
    }
}
