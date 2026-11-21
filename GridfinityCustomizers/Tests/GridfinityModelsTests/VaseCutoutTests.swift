import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityModels

struct VaseCutoutTests {
    let refs = VaseReference.refs

    @Test(arguments: ["m_pinch", "m_pinch_2x1_nozzle04", "m_pinch_nozzle10"])
    func `the pinch matches OpenSCAD`(_ name: String) async throws {
        let g = VaseGeometry(try VaseReference.configuration(name))
        try await expectMatchesReference(name, g.pinch(cornerSegments: 16), references: refs)
    }

    @Test func `the X profile matches OpenSCAD`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_profile_x"))
        try await expectMatchesReference("m_profile_x", g.profileX().extruded(height: 1), references: refs)
    }

    /// At 45 segments the minkowski's straight edges sit at the circle polygon's apothem, so
    /// this case tells `SquareMinkowskiCircle` from a round offset (at 64 they coincide).
    @Test func `the X profile matches OpenSCAD at 45 segments`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_profile_x_fn45"))
        try await expectMatchesReference(
            "m_profile_x_fn45", g.profileX().extruded(height: 1), references: refs, segments: 45
        )
    }

    @Test func `the base X profile matches OpenSCAD`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("m_profile_x_base"))
        try await expectMatchesReference("m_profile_x_base", g.profileX(0.1).extruded(height: 1), references: refs)
    }

    @Test(arguments: 0..<4)
    func `the X cutouts match OpenSCAD`(_ n: Int) async throws {
        let name = "m_block_x_\(n)"
        let g = VaseGeometry(try VaseReference.configuration(name))
        try await expectMatchesReference(name, g.cutouts(), references: refs)
    }

    @Test(arguments: VaseBaseStyle.allCases)
    func `the cutouts are one X per selected cell`(_ style: VaseBaseStyle) async throws {
        var c = VaseConfiguration()
        c.gridX = 5
        c.gridY = 3
        c.baseStyle = style
        let g = VaseGeometry(c)
        // 5 x 3 cells: all 15, the 4 corners, the 12 edge cells, auto 6 (corners and odd, odd)
        let cells = [15, 4, 12, 6, 0][style.rawValue]
        let selected = (1...5).flatMap { i in (1...3).map { j in (i, j) } }.filter { g.hasCutout($0.0, $0.1) }
        #expect(selected.count == cells)
        let one = try await measure(g.cutoutX()).volume
        let all = try await measure(g.cutouts()).volume
        let expected = Double(cells) * one
        #expect(abs(all - expected) < 1e-6 * max(expected, 1))
        if style == .none { #expect(all == 0) }
    }
}
