import Testing
import Foundation
import Cadova
@testable import GridfinityModels

/// Opt-in: writes the Swift geometry of each image case as `<case>-swift.stl` for
/// LiddedBin/Reference/tools/render_section.py. Run with
/// `GRIDFINITY_IMAGES=<dir> swift test --skip-update --filter VaseImageExport`.
struct VaseImageExport {
    static let directory = ProcessInfo.processInfo.environment["GRIDFINITY_IMAGES"]

    /// Reference case name and the Swift geometry for it.
    static let cases: [(String, @Sendable () throws -> any Geometry3D)] = [
        ("m_shell", { VaseGeometry(try VaseReference.configuration("m_shell")).shell(cornerSegments: 16) }),
        ("m_tab_solids_s2", { VaseGeometry(try VaseReference.configuration("m_tab_solids_s2")).tabSolids() }),
        ("m_tab_cutter_s2", { VaseGeometry(try VaseReference.configuration("m_tab_cutter_s2")).tabCutter() }),
        ("m_scoop_ramp", { VaseGeometry(try VaseReference.configuration("m_scoop_ramp")).scoopRamp() }),
        ("m_scoop_wall", { VaseGeometry(try VaseReference.configuration("m_scoop_wall")).scoopWall() }),
        ("m_inset", { VaseGeometry(try VaseReference.configuration("m_inset")).inset() }),
        ("m_funnel_out_3x1_s2", {
            let g = VaseGeometry(try VaseReference.configuration("m_funnel_out_3x1_s2"))
            return g.funnelPattern(g.funnelOutside())
        }),
        ("m_funnel_in_3x1_s2", {
            let g = VaseGeometry(try VaseReference.configuration("m_funnel_in_3x1_s2"))
            return g.funnelPattern(g.funnelInside())
        }),
        ("m_divider", { VaseGeometry(try VaseReference.configuration("m_divider")).divider() }),
        ("m_pinch", { VaseGeometry(try VaseReference.configuration("m_pinch")).pinch(cornerSegments: 16) }),
        ("m_block_x_3", { VaseGeometry(try VaseReference.configuration("m_block_x_3")).cutouts() }),
        ("vase_default", { VaseGeometry(try VaseReference.configuration("vase_default")).bin(cornerSegments: 16) }),
        ("vase_3x1_div2_auto", {
            VaseGeometry(try VaseReference.configuration("vase_3x1_div2_auto")).bin(cornerSegments: 16)
        }),
        ("vase_internal12", { VaseGeometry(try VaseReference.configuration("vase_internal12")).bin(cornerSegments: 16) }),
        ("vase_internal12_patched", {
            VaseGeometry(try VaseReference.configuration("vase_internal12_patched", original: false))
                .bin(cornerSegments: 16)
        }),
        ("vase_base", { VaseGeometry(try VaseReference.configuration("vase_base")).base() }),
    ]

    @Test(.enabled(if: directory != nil))
    func `export the image cases as STL`() async throws {
        let dir = URL(filePath: try #require(Self.directory), directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, make) in Self.cases {
            let g = try make().withSegmentation(count: 64)
            let file = try await ModelFileGenerator.build(named: name, options: .format3D(.stl)) { g }
            try await file.write(to: dir.appending(path: "\(name)-swift.stl"))
        }
    }
}
