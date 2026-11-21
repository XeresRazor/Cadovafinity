import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityModels

struct VaseBaseTests {
    let refs = VaseReference.refs

    @Test func `the base matches OpenSCAD, magic slice included`() async throws {
        let base = VaseGeometry(try VaseReference.configuration("vase_base")).base()
        try await expectMatchesReference("vase_base", base, references: refs)
        try await expectSectionsMatchReference("vase_base", base, references: refs)
    }

    @Test func `the plain base matches OpenSCAD`() async throws {
        let base = VaseGeometry(try VaseReference.configuration("vase_base_plain")).base()
        try await expectMatchesReference("vase_base_plain", base, references: refs)
    }

    @Test func `the base blanks match OpenSCAD`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_base_blank"))
        try await expectMatchesReference("m_base_blank", g.baseBlank(0), references: refs)
        let inner = VaseGeometry(try VaseReference.configuration("m_base_blank_inner"))
        try await expectMatchesReference(
            "m_base_blank_inner", inner.baseBlank(inner.configuration.nozzle * 4), references: refs
        )
    }

    @Test func `the magnet blanks match OpenSCAD`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_magnet_boss"))
        try await expectMatchesReference("m_magnet_boss", g.magnetBlank(g.configuration.nozzle), references: refs)
        let h = VaseGeometry(try VaseReference.configuration("m_magnet_hole"))
        try await expectMatchesReference("m_magnet_hole", h.magnetBlank(0, half: false), references: refs)
    }

    @Test func `the base does not depend on the bin's size or height`() async throws {
        var a = VaseConfiguration()
        var b = a
        b.gridX = 4; b.gridY = 3; b.gridZ = 2; b.compartments = 5; b.heightMode = .externalMillimeters
        let va = try await measure(VaseGeometry(a).base()).volume
        let vb = try await measure(VaseGeometry(b).base()).volume
        #expect(va == vb)
        a.baseStyle = .none
        #expect(try await measure(VaseGeometry(a).base()).max.z < 1e-9)   // no cross above z = 0
    }
}
