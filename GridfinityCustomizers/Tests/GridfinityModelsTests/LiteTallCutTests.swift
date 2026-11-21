import Testing
import Foundation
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

    /// `gridx=gx gridy=gy divx=nx divy=ny style_tab=tab`, 6 units.
    static func shallow(_ gx: Double, _ gy: Double, _ nx: Int, _ ny: Int, tab: TabStyle = .auto,
                        units: Double = 6) -> LiteConfiguration {
        LiteTests.lite(gx, gy, units) { $0.compartmentsX = nx; $0.compartmentsY = ny; $0.tabStyle = tab }
    }

    @Test func `the prism is used only where the tall cutters are their main piece`() {
        // v_cut_tab = d_tabh - 2 r_f1 / tan(a_tab), v_cut_lip = d_wall2 - d_wall - d_clear, 2 r_f2 + 0.1
        let vCutTab = 15.85 - 1.2 / tan(36 * Double.pi / 180), vCutLip = 4 - 0.8 - 0.25 * 2.0.squareRoot() - 0.95 - 0.25
        #expect(abs(vCutTab + 5.7 - 19.8983) < 1e-4)
        /// A bin `rows` deep with compartments `ylen` deep (ylen = (42 gy - 1.2) / rows - 1.2).
        func inside(_ ylen: Double, rows: Int, _ tab: TabStyle) -> Bool {
            let gy = ((ylen + 1.2) * Double(rows) + 1.2) / 42
            return LiteDesign(Self.shallow(2, gy, 1, rows, tab: tab)).tallCuttersAreMainPieces(tab: tab)
        }
        // Behind the front row, fillet_cutter(1) has no free depth in front: ylen >= v_cut_tab + 5.7
        for tab in [TabStyle.full, .auto, .left, .center, .right] {
            for rows in 2...4 {
                #expect(inside(19.899, rows: rows, tab) && !inside(19.898, rows: rows, tab), "\(tab) \(rows)")
            }
            // One row has v_cut_lip in front, which the lean at the hollow's top (22.95 / 131.2 of
            // the top's) fills at ylen = v_cut_tab + v_cut_lip + 5.7 - v_cut_lip * 131.2 / 22.95
            let one = vCutTab + vCutLip + 5.7 - vCutLip * 131.2 / 22.95
            #expect(abs(one - 12.1324) < 1e-4)
            #expect(inside(one + 1e-3, rows: 1, tab) && !inside(one - 1e-3, rows: 1, tab), "\(tab)")
        }
        // Without tabs the shortest piece is the front row's with two rows or more (ylen - v_cut_lip,
        // nothing free behind it) and the single row's (ylen - 2 v_cut_lip, v_cut_lip free behind)
        #expect(inside(vCutLip + 5.7 + 1e-3, rows: 2, .none) && !inside(vCutLip + 5.7 - 1e-3, rows: 2, .none))
        #expect(inside(2 * vCutLip + 5.7 - vCutLip + 1e-3, rows: 1, .none))
        #expect(!inside(2 * vCutLip + 5.7 - vCutLip - 1e-3, rows: 1, .none))
        // In range: 2 per cell along Y is under the threshold (19.2 to 19.5 mm), 1.5 per cell over
        // it (24.75 and 26.4), one row half a cell deep (18.6) over the one-row threshold
        let cases: [(LiteConfiguration, LiteTallCut)] = [
            (Self.shallow(1, 1, 1, 2), .cutters),           // 19.2
            (Self.shallow(2, 2, 2, 4), .cutters),           // 19.5
            (Self.shallow(1.5, 1.5, 1, 3), .cutters),       // 19.4
            (Self.shallow(1, 1, 4, 4), .cutters),           // 9
            (Self.shallow(0.5, 0.5, 1, 1), .prism),         // 18.6, one row
            (Self.shallow(2, 2, 2, 3), .prism),             // 26.4
            (Self.shallow(2.5, 2.5, 1, 4), .prism),         // 24.75
            (Self.shallow(1, 1, 4, 4, tab: .none), .prism), // 9, no tabs
            (Self.shallow(0.5, 0.5, 2, 2, tab: .none), .prism),
            (LiteConfiguration(), .prism),
        ]
        for (c, cut) in cases {
            #expect(LiteDesign(c).productionTallCut == cut, "\(c.gridY) / \(c.compartmentsY), \(c.tabStyle)")
        }
    }

    @Test func `the tab style is listed where it changes the part`() {
        // 2 units has no tabs, but compartments under 21.54 mm take the tall bin's tab pieces
        #expect(LiteDesign(Self.shallow(1.5, 0.5, 1, 2, units: 2)).tabStyleChangesPart)
        #expect(LiteDesign(Self.shallow(1, 1, 1, 2, units: 2)).tabStyleChangesPart)
        #expect(!LiteDesign(Self.shallow(1, 1, 1, 1, units: 2)).tabStyleChangesPart)
        #expect(!LiteDesign(Self.shallow(0.5, 0.5, 1, 1, units: 2)).tabStyleChangesPart)
        #expect(!LiteDesign(Self.shallow(2, 2, 2, 3, units: 2)).tabStyleChangesPart)
        #expect(LiteDesign(Self.shallow(1, 1, 1, 1, units: 3)).tabStyleChangesPart)
    }

    @Test func `shallow compartments match the file with the production tall cut`() async throws {
        let cases: [(String, LiteConfiguration)] = [
            ("lite_1x1x12_div4x4", Self.shallow(1, 1, 4, 4, units: 12)),
            ("lite_1x1x6_div4x4_full", Self.shallow(1, 1, 4, 4, tab: .full)),
            ("lite_4x1x6_div1x4_tab3", Self.shallow(4, 1, 1, 4, tab: .center)),
            ("lite_1x1x6_div1x2", Self.shallow(1, 1, 1, 2)),
            ("lite_1_5x0_5x2_div1x2_tab0", Self.shallow(1.5, 0.5, 1, 2, tab: .full, units: 2)),
            ("lite_1_5x0_5x2_div1x2_tab5", Self.shallow(1.5, 0.5, 1, 2, tab: .none, units: 2)),
            ("lite_2x2x6_div2x3", Self.shallow(2, 2, 2, 3)),
        ]
        for (name, c) in cases {
            let design = LiteDesign(c)
            try await expectMatchesReference(name, design.geometry(cornerSegments: 16, tallCut: design.productionTallCut), references: refs)
        }
        // The prism differs from the file just under the threshold (19.2 mm): +0.14 percent
        let prism = try await measure(LiteDesign(Self.shallow(1, 1, 1, 2)).geometry(cornerSegments: 16, tallCut: .prism))
        let file = try refs.metrics("lite_1x1x6_div1x2")
        #expect(abs(prism.volume - file.volume) / file.volume > 1e-3)
        // The tab style shapes the hollow of a bin too short for tabs
        let full = try refs.metrics("lite_1_5x0_5x2_div1x2_tab0"), none = try refs.metrics("lite_1_5x0_5x2_div1x2_tab5")
        #expect(abs(full.volume - none.volume) > 100)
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
