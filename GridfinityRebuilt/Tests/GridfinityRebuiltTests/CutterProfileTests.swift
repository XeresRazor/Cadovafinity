import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityRebuilt

struct CutterProfileTests {
    let refs = ReferenceSet.containing()
    let d = Dimensions.standard

    func expectProfile(_ name: String, _ points: [Vector2D], segments: Int = 64,
                       sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await expectMatchesReference(name, Polygon(points).extruded(height: 1), references: refs,
                                         segments: segments, sourceLocation: sourceLocation)
    }

    func expectExtrusions(_ name: String, _ spans: [ClosedRange<Double>],
                          sourceLocation: SourceLocation = #_sourceLocation) async throws {
        let g = Union { for s in spans { Rectangle([10, 5]).extruded(height: s.upperBound - s.lowerBound).translated(z: s.lowerBound) } }
        try await expectMatchesReference(name, g, references: refs, sourceLocation: sourceLocation)
    }

    @Test func `tab constants match standard.scad`() {
        #expect(d.dTabh == 15.85 && d.dTabw == 42 && d.aTab == 36)
    }

    @Test func `scoop profile matches OpenSCAD`() async throws {
        try await expectProfile("profile_cutter_scoop", d.cutterProfile(height: 34.8, length: 79.95, scoop: 1, binHeight: 37, segments: 64))
    }
    @Test func `short profile clips the scoop at the back`() async throws {
        try await expectProfile("profile_cutter_short", d.cutterProfile(height: 34.8, length: 19.7, scoop: 1, binHeight: 37, segments: 64))
    }
    @Test func `profile without a scoop matches OpenSCAD`() async throws {
        try await expectProfile("profile_cutter_noscoop", d.cutterProfile(height: 34.8, length: 40, scoop: 0, binHeight: 37, segments: 64))
    }
    @Test func `half scoop matches OpenSCAD`() async throws {
        try await expectProfile("profile_cutter_half", d.cutterProfile(height: 34.8, length: 40, scoop: 0.5, binHeight: 37, segments: 64))
    }
    @Test func `scoop with 45 segments matches OpenSCAD`() async throws {
        try await expectProfile("profile_cutter_fn45", d.cutterProfile(height: 34.8, length: 79.95, scoop: 1, binHeight: 37, segments: 45), segments: 45)
    }
    @Test func `tab and lip triangles match OpenSCAD`() async throws {
        try await expectProfile("profile_tab", d.cutterTab(height: 34.8, tab: d.dTabh, angle: d.aTab))
        try await expectProfile("profile_tab_lip", d.cutterTab(height: 34.8, tab: d.dWall2 - d.dWall + 1.2, angle: 45))
        #expect(d.cutterTab(height: 34.8, tab: 0, angle: 45).isEmpty)
    }
    @Test func `extrusions match transform_main and transform_tab`() async throws {
        try await expectExtrusions("transform_main_40", [try #require(d.mainExtrusion(40))])
        try await expectExtrusions("transform_tab_left", d.tabExtrusions(type: -1, xlen: 81.6, cut: d.dWall2 - d.dWall - d.dClear))
        try await expectExtrusions("transform_tab_center", d.tabExtrusions(type: 0, xlen: 81.6, cut: 0))
        try await expectExtrusions("transform_tab_right", d.tabExtrusions(type: 1, xlen: 81.6, cut: 0))
        #expect(d.mainExtrusion(5) == nil)
    }
}
