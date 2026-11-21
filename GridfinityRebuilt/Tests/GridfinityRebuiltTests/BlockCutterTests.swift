import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityRebuilt

struct BlockCutterTests {
    let refs = ReferenceSet.containing()

    static func bin(_ gx: Double, _ gy: Double, _ dh: Double, lip: LipStyle = .regular) -> BinGeometry {
        BinGeometry(gridX: gx, gridY: gy, height: dh, lipStyle: lip)
    }

    func expectCutter(_ name: String, _ bin: BinGeometry, _ x: Double, _ y: Double, _ w: Double, _ h: Double,
                      tab: Int, scoop: Double, filleted: Bool = true,
                      sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await expectMatchesReference(
            name, BlockCutter(bin: bin, x: x, y: y, w: w, h: h, tab: tab, scoop: scoop, filleted: filleted),
            references: refs, sourceLocation: sourceLocation)
    }

    @Test func `derived values match block_cutter`() {
        let f = BlockCutter(bin: Self.bin(2, 2, 37), x: 0, y: 0, w: 2, h: 2, tab: 2, scoop: 1).frame
        #expect(abs(f.vCutLip - 1.646447) < 1e-6 && abs(f.vLenLip - 3.096447) < 1e-6)
        #expect(abs(f.vCutTab - 14.1983417) < 1e-6)
        #expect(abs(f.xlen - 81.6) < 1e-9 && abs(f.ylen - 81.6) < 1e-9)
        #expect(f.partialTab && f.style == -1 && f.xcutfirst && f.xcutlast && !f.zsmall)
        let small = BlockCutter(bin: Self.bin(2, 2, 9), x: 0, y: 0, w: 1, h: 1, tab: 1, scoop: 0).frame
        #expect(small.zsmall && !small.partialTab)
    }

    @Test func `first compartment of a 2x1x3 bin`() async throws {
        try await expectCutter("cutter_first_auto", Self.bin(2, 1, 16), 0, 0, 1, 1, tab: 1, scoop: 1)
    }
    @Test func `last compartment with a full tab`() async throws {
        try await expectCutter("cutter_last_full", Self.bin(3, 2, 37), 2, 1, 1, 1, tab: 0, scoop: 1)
    }
    @Test func `interior compartment without a tab`() async throws {
        try await expectCutter("cutter_interior_none", Self.bin(3, 3, 37), 1, 1, 1, 1, tab: 5, scoop: 1)
    }
    @Test func `back row without a tab keeps the lip triangle`() async throws {
        try await expectCutter("cutter_none_lastrow", Self.bin(1, 2, 37), 0, 1, 1, 1, tab: 5, scoop: 1)
    }
    @Test(arguments: [(2, "cutter_partial_left"), (3, "cutter_partial_center"), (4, "cutter_partial_right")])
    func `partial tabs`(_ tab: Int, _ name: String) async throws {
        try await expectCutter(name, Self.bin(2, 2, 37), 0, 0, 2, 2, tab: tab, scoop: 1)
    }
    @Test func `automatic tab in a middle column`() async throws {
        try await expectCutter("cutter_auto_middle", Self.bin(6, 1, 37), 2, 0, 2, 1, tab: 1, scoop: 1)
    }
    @Test func `short bin without a scoop`() async throws {
        try await expectCutter("cutter_zsmall_noscoop", Self.bin(2, 2, 9), 0, 0, 1, 1, tab: 1, scoop: 0)
    }
    @Test func `lipless cutter without a scoop`() async throws {
        try await expectCutter("cutter_lipless_noscoop", Self.bin(2, 1, 16, lip: .removed), 0, 0, 1, 1, tab: 1, scoop: 0)
    }
    @Test func `half scoop`() async throws {
        try await expectCutter("cutter_scoop05", Self.bin(1, 1, 37), 0, 0, 1, 1, tab: 1, scoop: 0.5)
    }
    /// `xlen - d_tabw` is 9.0 here, between `2 * r_f2` and `4 * r_f2`: no partial tab, although a
    /// left tab's extrusion beside it would have a positive length.
    @Test func `narrow compartment just under the partial tab threshold`() async throws {
        #expect(!BlockCutter(bin: Self.bin(5, 1, 37), x: 1.25, y: 0, w: 1.25, h: 1, tab: 2, scoop: 1).frame.partialTab)
        try await expectCutter("cutter_narrow_left", Self.bin(5, 1, 37), 1.25, 0, 1.25, 1, tab: 2, scoop: 1)
    }
    /// Q29: the automatic tab is on the left when `x == 0`, also without a lip.
    @Test func `lipless wide compartment gets a left automatic tab`() async throws {
        try await expectCutter("cutter_lipless_auto_wide", Self.bin(2, 1, 16, lip: .removed), 0, 0, 2, 1, tab: 1, scoop: 1)
    }
    @Test func `pieces without fillets match the raw references`() async throws {
        try await expectCutter("cutter_last_full_raw", Self.bin(3, 2, 37), 2, 1, 1, 1, tab: 0, scoop: 1, filleted: false)
        try await expectCutter("cutter_zsmall_noscoop_raw", Self.bin(2, 2, 9), 0, 0, 1, 1, tab: 1, scoop: 0, filleted: false)
    }
    /// A partial tab's groups 0 and 2 meet exactly on the faces of the tab triangle (one is the
    /// profile minus the triangle, the other the profile within it), so the union of all groups has
    /// a zero-thickness crack there, in OpenSCAD's mesh and in this one alike. A boolean between two
    /// such meshes is unreliable: for these two cases Swift minus OpenSCAD comes out at 148.71 mm^3
    /// and OpenSCAD minus Swift at 3e-4 mm^3, although the volumes agree to 1e-11 relative (which
    /// valid meshes cannot do), and a ray cast from inside the reported region finds the same
    /// crossings in both meshes. So the whole cutter is compared by volume and bounds, and each
    /// group, which has no crack, with every check (symmetric differences 5e-6 to 6e-5 mm^3).
    @Test(arguments: [(2, "cutter_partial_left"), (3, "cutter_partial_center")])
    func `partial tab pieces without fillets match the raw references`(_ tab: Int, _ name: String) async throws {
        let cutter = BlockCutter(bin: Self.bin(2, 2, 37), x: 0, y: 0, w: 2, h: 2, tab: tab, scoop: 1, filleted: false)
        try await expectMatchesReference("\(name)_raw", cutter, references: refs, symmetricDifferenceTolerance: nil)
        let groups = cutter.pieces(scoopSegments: 64)
        #expect(groups.map(\.fillet) == [3, 2, 1, 0])
        for g in groups {
            try await expectMatchesReference("\(name)_raw_g\(g.fillet)", cutter.rawGroup(g.pieces), references: refs)
        }
    }
    @Test func `fillet groups follow the branches`() {
        let partial = BlockCutter(bin: Self.bin(2, 2, 37), x: 0, y: 0, w: 2, h: 2, tab: 3, scoop: 1).pieces(scoopSegments: 64)
        #expect(partial.map(\.fillet) == [3, 2, 1, 0])
        #expect(partial[0].pieces.count >= 2)   // a center tab has a cutter on both sides
        let small = BlockCutter(bin: Self.bin(2, 2, 9), x: 0, y: 0, w: 1, h: 1, tab: 1, scoop: 0).pieces(scoopSegments: 64)
        #expect(small.map(\.fillet) == [1, 0])
    }
}
