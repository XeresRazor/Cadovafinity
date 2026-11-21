import Testing
import Cadova
import GridfinityRebuilt
import GridfinityTestSupport
@testable import GridfinityModels

/// Whole bins against gridfinity-rebuilt-bins.scad run with `-D` defines. Each configuration
/// equals the case's effective defines: the file's defaults (3x2x6, `style_hole = 4`,
/// `style_tab = 1`, `scoop = 1`, solid) apply where a case does not set them, and they are also
/// `BinConfiguration`'s defaults. Most cases have a regular lip, where `lipStyleShapesWall` makes
/// no difference; the unpatched lip cases use `openSCADOriginal`, the `_fixed` cases run the
/// patched copy `Reference/generated/bins-lipfix.scad` (Q21).
struct BinTests {
    let refs = ReferenceSet.containing()

    static func bin(
        _ gx: Double, _ gy: Double, _ gz: Double = 6, _ base: BinConfiguration = BinConfiguration(),
        configure: (inout BinConfiguration) -> Void = { _ in }
    ) -> BinConfiguration {
        var c = base
        c.gridX = gx
        c.gridY = gy
        c.gridZ = gz
        configure(&c)
        return c
    }

    static func compartments(_ x: Int, _ y: Int) -> (inout BinConfiguration) -> Void {
        { $0.interior = .compartments; $0.compartmentsX = x; $0.compartmentsY = y; $0.holeStyle = .none }
    }

    /// `gridx=2 gridy=1 divx=2 divy=1 gridz_define=2 gridz=40 style_hole=0` with `style_lip = lip`.
    static func lipMode2(_ lip: LipStyle, _ base: BinConfiguration) -> BinConfiguration {
        bin(2, 1, 40, base) {
            compartments(2, 1)(&$0)
            $0.lipStyle = lip
            $0.heightMode = .externalMillimeters
        }
    }

    func expectBin(
        _ name: String, _ c: BinConfiguration,
        symmetricDifferenceTolerance: Double? = defaultSymmetricDifferenceTolerance,
        sourceLocation: SourceLocation = #_sourceLocation
    ) async throws {
        try await expectMatchesReference(
            name, BinDesign(c).geometry(cornerSegments: 16), references: refs,
            symmetricDifferenceTolerance: symmetricDifferenceTolerance, sourceLocation: sourceLocation
        )
    }

    // MARK: Sizes

    @Test func `the default bin's sizes`() {
        let design = BinDesign(BinConfiguration())
        #expect(abs(design.storageHeight - 37) < 1e-9)
        #expect(abs(design.topHeight - 45.548) < 1e-9)
        #expect(abs(design.width - 125.5) < 1e-9)
        #expect(abs(design.depth - 83.5) < 1e-9)
    }

    @Test func `tabs need a bin of at least three units`() {
        #expect(!BinDesign(Self.bin(2, 2, 2)).tabsPossible)
        #expect(BinDesign(Self.bin(2, 2, 3)).tabsPossible)
    }

    // MARK: Solid bins and holes

    @Test func `the default is the original's solid bin with refined holes`() async throws {
        try await expectBin("bins_default", BinConfiguration())
    }

    @Test func `magnet and slit holes`() async throws {
        try await expectBin("bins_1x1x3_holes1", Self.bin(1, 1, 3) { $0.holeStyle = .magnet })
        try await expectBin("bins_1x1x3_holes3", Self.bin(1, 1, 3) { $0.holeStyle = .magnetAndScrewSlit })
    }

    // MARK: Compartments and tabs

    @Test func `two compartments in a 2x1x3 bin`() async throws {
        try await expectBin("bins_2x1x3_div2x1", Self.bin(2, 1, 3, configure: Self.compartments(2, 1)))
    }

    @Test func `full tabs on six compartments with an interior column`() async throws {
        try await expectBin("bins_3x2x6_div3x2_full", Self.bin(3, 2) { Self.compartments(3, 2)(&$0); $0.tabStyle = .full })
    }

    @Test(arguments: [(TabStyle.left, "bins_2x2x6_div1x1_tab2"), (.center, "bins_2x2x6_div1x1_tab3"),
                      (.right, "bins_2x2x6_div1x1_tab4"), (.none, "bins_2x2x6_div1x1_tab5")])
    func `tab styles of a single 2x2 compartment`(_ tab: TabStyle, _ name: String) async throws {
        try await expectBin(name, Self.bin(2, 2) { Self.compartments(1, 1)(&$0); $0.tabStyle = tab })
    }

    @Test func `auto tabs go left, center and right across a row`() async throws {
        // The largest symmetric difference of the bin cases (0.042 mm^3, under the default limit)
        // is the float32 rounding of the reference STL over this bin's large surface: against an
        // unrounded OpenSCAD export the same geometry measures 1.1e-4 mm^3.
        try await expectBin("bins_6x1x6_div3x1_auto", Self.bin(6, 1, configure: Self.compartments(3, 1)))
    }

    @Test func `a two-unit bin has no tabs`() async throws {
        // Q26: ($dh + h_base) / 7 < 3
        let c = Self.bin(2, 2, 2, configure: Self.compartments(2, 2))
        #expect(!BinDesign(c).tabsPossible)
        try await expectBin("bins_2x2x2_div2x2", c)
    }

    @Test func `no scoop leaves the front lip triangle`() async throws {
        try await expectBin("bins_noscoop", Self.bin(2, 1, 3) { Self.compartments(2, 1)(&$0); $0.scoop = 0 })
    }

    @Test func `a half scoop in a snapped internal-millimeter bin`() async throws {
        let c = Self.bin(2, 2, 20) {
            Self.compartments(2, 2)(&$0)
            $0.scoop = 0.5
            $0.heightMode = .internalMillimeters
            $0.snapHeight = true
        }
        try await expectBin("bins_scoop05_zsnap", c)
    }

    @Test func `four compartments per cell`() async throws {
        // Q28 and Q30: the original's behavior (unvalidated). Along Y every tab closes its pocket.
        try await expectBin("bins_1x1x6_div4x4", Self.bin(1, 1, configure: Self.compartments(4, 4)))
    }

    /// The disconnected shells of a bin: one for a bin whose pockets are all open, one more for
    /// each closed pocket (an inner shell of the mesh).
    static func shells(_ c: BinConfiguration) async throws -> Int {
        let g = BinDesign(c).geometry(cornerSegments: 16).withSegmentation(count: 64)
        return try await ModelFileGenerator.evaluate { await $0.components(of: g).count }
    }

    @Test func `a tab that spans the compartment leaves the pockets open at two per cell`() async throws {
        // Q30: the page's 4 x 4 request becomes 4 x 2, and every pocket opens
        let requested = Self.bin(1, 1, configure: Self.compartments(4, 4))
        let v = requested.validated()
        #expect(v.compartmentsX == 4 && v.compartmentsY == 2 && v.tabStyle == .auto)
        #expect(try await Self.shells(requested) == 17)
        #expect(try await Self.shells(v) == 1)
        try await expectBin("bins_1x1x6_div4x2", v)
    }

    @Test func `a bin half a cell deep without its tab is open`() async throws {
        // Q30: with the auto tab the one compartment is closed; validation removes the tab
        let requested = Self.bin(1, 0.5, configure: Self.compartments(1, 1))
        let v = requested.validated()
        #expect(v.tabStyle == .none)
        #expect(try await Self.shells(requested) == 2)
        #expect(try await Self.shells(v) == 1)
    }

    @Test func `a half-cell-wide bin`() async throws {
        try await expectBin("bins_half_0_5", Self.bin(0.5, 1, 3, configure: Self.compartments(1, 1)))
    }

    @Test func `two by two compartments in half a cell clip the filleted cutters`() async throws {
        try await expectBin("bins_0_5x0_5x2_div2x2", Self.bin(0.5, 0.5, 2, configure: Self.compartments(2, 2)))
    }

    // MARK: Lip styles (Q2, Q21, Q25)

    @Test func `the removed lip stays in the original and goes in the port`() async throws {
        let original = Self.lipMode2(.removed, .openSCADOriginal)
        try await expectBin("bins_lip1_mode2", original)
        var port = original
        port.lipStyleShapesWall = true
        try await expectBin("bins_lip1_mode2_fixed", port)
        #expect(abs(BinDesign(original).topHeight - 40) < 1e-9 && abs(BinDesign(port).topHeight - 36.452) < 1e-9)
    }

    @Test func `the height-keeping removed lip stays in the original`() async throws {
        let original = Self.lipMode2(.removedKeepHeight, .openSCADOriginal)
        try await expectBin("bins_lip2_mode2", original)
        #expect(abs(BinDesign(original).topHeight - 47.096) < 1e-9)
    }

    @Test func `the height-keeping removed lip goes in the port`() async throws {
        let port = Self.lipMode2(.removedKeepHeight, BinConfiguration())
        try await expectBin("bins_lip2_mode2_fixed", port)
        #expect(abs(BinDesign(port).topHeight - 43.548) < 1e-9)
    }

    @Test func `the patched file matches the design for a regular lip`() async throws {
        try await expectBin("bins_lip0_patched", Self.bin(2, 1, 3, configure: Self.compartments(2, 1)))
    }

    @Test func `the lip patch changes nothing for a regular lip`() throws {
        let a = try refs.metrics("bins_2x1x3_div2x1"), b = try refs.metrics("bins_lip0_patched")
        #expect(abs(a.volume - b.volume) <= 1e-9 * a.volume)
    }

    // MARK: Base: corners and sub-divisions (Q4, Q6, Q7, Q22)

    @Test func `corner holes under a one-and-a-half cell bin`() async throws {
        // Q7: automatic half-cell feet
        let c = Self.bin(1.5, 1) {
            Self.compartments(1, 1)(&$0)
            $0.holeStyle = .magnetAndScrew
            $0.onlyCorners = true
        }
        try await expectBin("bins_corners_half", c)
    }

    @Test func `corner holes with the refined style are magnet and screw holes`() async throws {
        // Q6: unvalidated, as the page offers Only corners only for hole styles 1 to 3
        try await expectBin("bins_corners_refined", Self.bin(2, 2, 3) { $0.onlyCorners = true })
    }

    @Test func `corner holes without a hole style are magnet holes`() async throws {
        // Q22: unvalidated, as Q6
        try await expectBin("bins_corners_style0", Self.bin(1, 1, 3) { $0.holeStyle = .none; $0.onlyCorners = true })
    }

    @Test func `sub-divided feet with magnet holes`() async throws {
        let c = Self.bin(1, 1, 3) { $0.baseDivisionX = .two; $0.baseDivisionY = .two; $0.holeStyle = .magnet }
        try await expectBin("bins_divbase2_holes", c)
    }

    @Test func `sub-divided feet without holes`() async throws {
        let c = Self.bin(1, 1, 3) { $0.baseDivisionX = .two; $0.baseDivisionY = .two; $0.holeStyle = .none }
        try await expectBin("bins_divbase2_noholes", c)
    }

    @Test func `sub-divided feet lose their holes as in the original`() throws {
        // Q4
        let a = try refs.metrics("bins_divbase2_holes"), b = try refs.metrics("bins_divbase2_noholes")
        #expect(abs(a.volume - b.volume) <= 1e-9 * a.volume)
    }

    // MARK: Cylinders (Q27)

    @Test func `cylinders along X`() async throws {
        let c = Self.bin(2, 1) {
            $0.interior = .cylinders
            $0.cylindersX = 2; $0.cylindersY = 1
            $0.cylinderDiameter = 12; $0.cylinderHeight = 10; $0.cylinderDepth = 1
            $0.cylinderOrientation = .x
            $0.holeStyle = .none
        }
        try await expectBin("bins_cyl_x", c)
    }

    @Test func `vertical cylinders`() async throws {
        let c = Self.bin(2, 2) {
            $0.interior = .cylinders
            $0.cylindersX = 3; $0.cylindersY = 2
            $0.cylinderDiameter = 10; $0.cylinderHeight = 5; $0.cylinderDepth = 2
            $0.cylinderOrientation = .z
            $0.holeStyle = .none
        }
        try await expectBin("bins_cyl_z", c)
    }

    // MARK: Internal block height (Q3)

    @Test func `internal block height with compartments reproduces the original`() async throws {
        // Q3: unvalidated, as the page never offers this combination
        try await expectBin("bins_internal_div", Self.bin(3, 2) { Self.compartments(2, 2)(&$0); $0.internalHeight = 10 })
    }

    @Test func `internal block height of a solid bin`() async throws {
        try await expectBin("bins_internal_solid", Self.bin(3, 2) { $0.internalHeight = 10; $0.holeStyle = .none })
    }
}
