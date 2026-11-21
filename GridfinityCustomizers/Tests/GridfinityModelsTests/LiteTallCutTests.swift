import Testing
import Cadova
import GridfinityRebuilt
import GridfinityTestSupport
@testable import GridfinityModels

/// The prism tall cut (`LiteTallCut.prism`, `TallCutterSection`) against the tall bin's cutters cut
/// to z = -1...11.25 in OpenSCAD, and whole lite bins built with it against the file.
struct LiteTallCutTests {
    let refs = ReferenceSet.containing()

    static func section(_ c: LiteConfiguration) -> TallCutterSection {
        let design = LiteDesign(c)
        return TallCutterSection(bin: design.tallBin(), countX: c.compartmentsX, countY: c.compartmentsY, z: -1...11.25)
    }

    @Test func `the section matches the tall cutters`() async throws {
        try await expectMatchesReference("lite_piece_tall_section", Self.section(LiteTests.pieces), references: refs)
        let partial = LiteTests.lite(2, 2) { $0.compartmentsX = 1; $0.compartmentsY = 1; $0.tabStyle = .center }
        try await expectMatchesReference("lite_piece_tall_section_partial", Self.section(partial), references: refs)
    }

    @Test func `the section follows an odd sphere`() async throws {
        let one = LiteTests.lite(1, 1) { $0.compartmentsX = 1; $0.compartmentsY = 1 }
        try await expectMatchesReference("lite_piece_tall_section_fn45", Self.section(one), references: refs, segments: 45)
    }

    @Test func `the design's tall cut spans the core and the slab`() {
        // The section's range in LiteDesign.tallCut must cover z = 0.39...10.25 and stay above -7.2
        let d = Dimensions.standard
        #expect(LiteDesign.prismRange.lowerBound > -7.2 && LiteDesign.prismRange.lowerBound < 0.39)
        #expect(LiteDesign.prismRange.upperBound > 2 * d.hBase + d.dClear)
    }

    @Test func `whole lite bins with the prism match the file`() async throws {
        try await expectMatchesReference("lite_holes3", LiteDesign(LiteTests.pieces).geometry(cornerSegments: 16, tallCut: .prism), references: refs)
        let partial = LiteTests.lite(2, 2) { $0.compartmentsX = 1; $0.compartmentsY = 1; $0.tabStyle = .center }
        try await expectMatchesReference("lite_2x2x6_div1x1_tab3", LiteDesign(partial).geometry(cornerSegments: 16, tallCut: .prism), references: refs)
        let row = LiteTests.lite(6, 1) { $0.compartmentsX = 3; $0.compartmentsY = 1 }
        try await expectMatchesReference("lite_6x1x6_div3x1_auto", LiteDesign(row).geometry(cornerSegments: 16, tallCut: .prism), references: refs)
        try await expectMatchesReference("lite_default", LiteDesign(LiteConfiguration()).geometry(cornerSegments: 16, tallCut: .prism), references: refs)
    }
}
