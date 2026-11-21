import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityModels

struct VaseBinTests {
    let refs = VaseReference.refs

    static let cases = ["vase_default", "vase_2x1_div3_broken", "vase_3x1_div2_auto", "vase_3x1_div2_left_tab36",
                        "vase_2x2_center_nolip", "vase_plain_internal_snap", "vase_short_bottomless", "vase_internal12",
                        "vase_1x1_div3_broken_nozzle10"]

    @Test(arguments: cases)
    func `the bin matches OpenSCAD`(_ name: String) async throws {
        let bin = VaseGeometry(try VaseReference.configuration(name)).bin(cornerSegments: 16)
        try await expectMatchesReference(name, bin, references: refs)
    }

    /// The sections cross both slab parities and the magic slice (all three of the first cases),
    /// and the hollow tab where it opens through the -Y wall, the funnels, the dividers' free top
    /// layer, the pinch and the lipless top (`vase_default`, `vase_3x1_div2_auto`,
    /// `vase_2x2_center_nolip`; see SECTIONS in generate.py).
    @Test(arguments: ["vase_default", "vase_2x1_div3_broken", "vase_short_bottomless", "vase_3x1_div2_auto",
                      "vase_2x2_center_nolip"])
    func `the bin's layers match OpenSCAD`(_ name: String) async throws {
        let bin = VaseGeometry(try VaseReference.configuration(name)).bin(cornerSegments: 16)
        try await expectSectionsMatchReference(name, bin, references: refs)
    }

    @Test func `the effective tab styles of the cases`() throws {
        func style(_ name: String) throws -> VaseTabStyle { VaseGeometry(try VaseReference.configuration(name)).tabStyle }
        #expect(try style("vase_default") == .continuous)
        #expect(try style("vase_2x1_div3_broken") == .broken)
        #expect(try style("vase_3x1_div2_auto") == .auto)
        #expect(try style("vase_3x1_div2_left_tab36") == .left)
        #expect(try style("vase_2x2_center_nolip") == .center)
        #expect(try style("vase_short_bottomless") == .none)
        #expect(try style("vase_internal12") == .continuous)   // the original's tab below the bed (QV1)
        #expect(try style("vase_1x1_div3_broken_nozzle10") == .broken)
    }
}
