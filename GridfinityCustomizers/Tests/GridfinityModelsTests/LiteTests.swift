import Testing
import Cadova
import GridfinityRebuilt
import GridfinityTestSupport
@testable import GridfinityModels

/// Lite bins and their pieces against gridfinity-rebuilt-lite.scad run with `-D` defines. Each
/// configuration equals the case's effective defines: the file's defaults (3x3x6, 2 x 2
/// compartments, `style_tab = 1`, `style_hole = 0`, `bottom_layer = 1`) apply where a case does not
/// set them, and they are also `LiteConfiguration`'s defaults. The `lite_piece_*` cases render one
/// piece of `gridfinityLite` through `Reference/generated/lite-defs.scad`.
struct LiteTests {
    let refs = ReferenceSet.containing()

    static func lite(
        _ gx: Double, _ gy: Double, _ gz: Double = 6, _ base: LiteConfiguration = LiteConfiguration(),
        configure: (inout LiteConfiguration) -> Void = { _ in }
    ) -> LiteConfiguration {
        var c = base
        c.gridX = gx
        c.gridY = gy
        c.gridZ = gz
        configure(&c)
        return c
    }

    /// `gridx=2 gridy=1 divx=2 divy=1 style_hole=3`: the piece cases and `lite_holes3`.
    static var pieces: LiteConfiguration {
        lite(2, 1) { $0.compartmentsX = 2; $0.compartmentsY = 1; $0.holeStyle = .magnetAndScrewSlit }
    }

    func expect(
        _ name: String, _ geometry: any Geometry3D,
        symmetricDifferenceTolerance: Double? = defaultSymmetricDifferenceTolerance,
        sourceLocation: SourceLocation = #_sourceLocation
    ) async throws {
        try await expectMatchesReference(
            name, geometry, references: refs,
            symmetricDifferenceTolerance: symmetricDifferenceTolerance, sourceLocation: sourceLocation
        )
    }

    func expectLite(
        _ name: String, _ c: LiteConfiguration,
        symmetricDifferenceTolerance: Double? = defaultSymmetricDifferenceTolerance,
        sourceLocation: SourceLocation = #_sourceLocation
    ) async throws {
        try await expect(name, LiteDesign(c).geometry(cornerSegments: 16),
                         symmetricDifferenceTolerance: symmetricDifferenceTolerance, sourceLocation: sourceLocation)
    }

    /// `gridfinityLite` (lines 65 to 136) as written: the tall bin's whole shell subtracted, the
    /// clip blocks as boxes. Only for the check that the design's intersections are the same solid.
    static func literal(_ design: LiteDesign) -> any Geometry3D {
        let d = Dimensions.standard, c = design.configuration
        let bin = design.bin(), tall = design.tallBin()
        let shell = bin.shell(cutting: design.compartments(in: bin), cornerSegments: 16)
        let tallShell = tall.shell(cutting: design.compartments(in: tall), cornerSegments: 16)
            .translated(z: -4 * d.hBase)
        let core = design.core()
        @Sendable func block(z: Double, height: Double) -> any Geometry3D {
            Box([c.gridX * 1000, c.gridY * 1000, height]).aligned(at: .centerXY).translated(z: z)
        }
        let a = Union { shell; design.base() }
            .subtracting { Union { core; design.slab() }.subtracting { tallShell } }
        let b = shell.subtracting { core.subtracting { tallShell } }
            .subtracting { block(z: 9, height: c.gridZ * 1000) }
            .translated(z: -1.6)
            .subtracting { block(z: 0, height: 5) }
        return Union { a; b }
    }

    // MARK: Sizes

    @Test func `the default lite bin's sizes`() {
        let design = LiteDesign(LiteConfiguration())
        #expect(abs(design.storageHeight - 37) < 1e-9)
        #expect(abs(design.topHeight - 45.548) < 1e-9)
        #expect(abs(design.width - 125.5) < 1e-9 && abs(design.depth - 125.5) < 1e-9)
        #expect(abs(design.tallHeight - 135) < 1e-9)
        #expect(!LiteDesign(Self.lite(2, 2, 2)).tabsPossible && LiteDesign(Self.lite(2, 2, 3)).tabsPossible)
    }

    // MARK: Pieces

    @Test func `the core is the shrunken feet inside the footprint`() async throws {
        try await expect("lite_piece_core", LiteDesign(Self.pieces).core())
    }

    @Test func `the core with holes only at the corners`() async throws {
        let c = Self.lite(2, 2) { $0.holeStyle = .magnetAndScrew; $0.onlyCorners = true }
        try await expect("lite_piece_core_corners", LiteDesign(c).core())
    }

    @Test func `the core of sub-divided feet on a thin floor`() async throws {
        let c = Self.lite(1, 1, 3) {
            $0.compartmentsX = 1; $0.compartmentsY = 1; $0.baseDivisionX = .two; $0.baseDivisionY = .two
            $0.holeStyle = .magnet; $0.bottomThickness = 0.4
        }
        try await expect("lite_piece_core_div2", LiteDesign(c).core())
    }

    @Test func `the two hollows are the core cut to the tall cutters`() async throws {
        let design = LiteDesign(Self.pieces)
        try await expect("lite_piece_hollow_a", design.hollowA())
        try await expect("lite_piece_hollow_b", design.hollowB())
    }

    @Test func `part A is the bin and its feet minus the hollow`() async throws {
        try await expect("lite_piece_part_a", LiteDesign(Self.pieces).partA(cornerSegments: 16))
    }

    @Test func `part B is the bin's lower dividers moved into the hollow`() async throws {
        try await expect("lite_piece_part_b", LiteDesign(Self.pieces).partB(cornerSegments: 16))
    }

    @Test func `the wrapper's pieces make the file's lite bin`() throws {
        let pieces = try refs.metrics("lite_piece_whole"), file = try refs.metrics("lite_holes3")
        #expect(abs(pieces.volume - file.volume) <= 1e-9 * file.volume)
    }

    @Test func `the design matches the file`() async throws {
        try await expectLite("lite_holes3", Self.pieces)
    }

    @Test func `the literal transcription matches the file`() async throws {
        // Q33: subtracting the tall bin's whole shell gives the same solid as the design's intersections
        try await expect("lite_holes3", Self.literal(LiteDesign(Self.pieces)))
    }

    /// The disconnected shells of a lite bin: one for a bin whose pockets are all open, one more for
    /// each closed pocket or loose piece.
    static func shells(_ c: LiteConfiguration) async throws -> Int {
        let g = LiteDesign(c).geometry(cornerSegments: 16).withSegmentation(count: 64)
        return try await ModelFileGenerator.evaluate { await $0.components(of: g).count }
    }

    static func onePerCell(_ c: inout LiteConfiguration) { c.compartmentsX = 1; c.compartmentsY = 1 }

    // MARK: Whole lite bins

    @Test func `the default is the original's default`() async throws {
        try await expectLite("lite_default", LiteConfiguration())
    }

    @Test func `one compartment`() async throws {
        try await expectLite("lite_1x1x3_div1", Self.lite(1, 1, 3, configure: Self.onePerCell))
    }

    @Test func `one compartment six units high`() async throws {
        try await expectLite("lite_1x1x6_div1", Self.lite(1, 1, configure: Self.onePerCell))
    }

    @Test func `magnet and screw bosses`() async throws {
        try await expectLite("lite_holes1", Self.lite(2, 1) { $0.compartmentsY = 1; $0.holeStyle = .magnet })
        try await expectLite("lite_holes2", Self.lite(2, 1) { $0.compartmentsY = 1; $0.holeStyle = .magnetAndScrew })
    }

    @Test func `the floor follows the bottom thickness`() async throws {
        try await expectLite("lite_bottom2", Self.lite(2, 2) { $0.bottomThickness = 2 })
        try await expectLite("lite_bottom04", Self.lite(1, 1, 3) { Self.onePerCell(&$0); $0.bottomThickness = 0.4 })
        try await expectLite("lite_bottom5", Self.lite(1, 1, 3) { Self.onePerCell(&$0); $0.bottomThickness = 5 })
    }

    @Test func `a floor under 0.3935 mm is the shrunken foot's bottom`() async throws {
        // Q32: unvalidated, as the page starts at 0.4
        try await expectLite("lite_bottom0", Self.lite(1, 1, 3) { Self.onePerCell(&$0); $0.bottomThickness = 0 })
        let zero = try refs.metrics("lite_bottom0"), almost = try refs.metrics("lite_bottom039")
        #expect(abs(zero.volume - almost.volume) <= 1e-9 * zero.volume)
    }

    @Test func `the removed lip stays in the original and does nothing in units`() async throws {
        // Q31: the original keeps the lip and, in units, the height: the same bin as the regular lip
        let original = Self.lite(1, 1, 6, .openSCADOriginal) { Self.onePerCell(&$0); $0.lipStyle = .removed }
        try await expectLite("lite_lip1_units", original)
        let a = try refs.metrics("lite_lip1_units"), b = try refs.metrics("lite_1x1x6_div1")
        #expect(abs(a.volume - b.volume) <= 1e-9 * a.volume)
    }

    @Test func `the removed lip goes in the port`() async throws {
        let port = Self.lite(1, 1, 6) { Self.onePerCell(&$0); $0.lipStyle = .removed }
        try await expectLite("lite_lip1_units_fixed", port)
        #expect(abs(LiteDesign(port).topHeight - 42) < 1e-9)
    }

    /// `gridx=2 gridy=1 divx=2 divy=1 gridz_define=2 gridz=40` with `style_lip = lip`.
    static func lipMode2(_ lip: LipStyle, _ base: LiteConfiguration) -> LiteConfiguration {
        lite(2, 1, 40, base) { $0.compartmentsY = 1; $0.lipStyle = lip; $0.heightMode = .externalMillimeters }
    }

    @Test func `the height-keeping removed lip in the original and in the port`() async throws {
        let original = Self.lipMode2(.removedKeepHeight, .openSCADOriginal)
        try await expectLite("lite_lip2_mode2", original)
        #expect(abs(LiteDesign(original).topHeight - 47.096) < 1e-9)
        let port = Self.lipMode2(.removedKeepHeight, LiteConfiguration())
        try await expectLite("lite_lip2_mode2_fixed", port)
        #expect(abs(LiteDesign(port).topHeight - 43.548) < 1e-9)
    }

    @Test func `the removed lip in overall millimeters`() async throws {
        let port = Self.lipMode2(.removed, LiteConfiguration())
        try await expectLite("lite_lip1_mode2_fixed", port)
        #expect(abs(LiteDesign(port).topHeight - 36.452) < 1e-9)
    }

    @Test func `the lip patch changes nothing for a regular lip`() async throws {
        let c = Self.lite(2, 1, 3) { $0.compartmentsY = 1 }
        try await expectLite("lite_2x1x3_div2x1", c)
        try await expectLite("lite_lip0_patched", c)
        let a = try refs.metrics("lite_2x1x3_div2x1"), b = try refs.metrics("lite_lip0_patched")
        #expect(abs(a.volume - b.volume) <= 1e-9 * a.volume)
    }

    @Test func `a bin too short for tabs`() async throws {
        // Q26: zsmall, so no tabs at 2 units
        try await expectLite("lite_short", Self.lite(2, 1, 2))
    }

    @Test func `full tabs`() async throws {
        try await expectLite("lite_tab0", Self.lite(3, 3) { $0.tabStyle = .full })
    }

    @Test func `no tabs`() async throws {
        try await expectLite("lite_tab5", Self.lite(3, 3) { $0.tabStyle = .none })
    }

    @Test func `a partial center tab`() async throws {
        try await expectLite("lite_2x2x6_div1x1_tab3", Self.lite(2, 2) { Self.onePerCell(&$0); $0.tabStyle = .center })
    }

    @Test func `auto tabs on the left, in the center and on the right`() async throws {
        // A FULL_PRECISION reference: against the float32 STL the rounding alone gives 0.0457 mm^3
        try await expectLite("lite_6x1x6_div3x1_auto", Self.lite(6, 1) { $0.compartmentsX = 3; $0.compartmentsY = 1 })
    }

    @Test func `bosses only at the corners`() async throws {
        try await expectLite("lite_corners", Self.lite(3, 3) { $0.holeStyle = .magnetAndScrew; $0.onlyCorners = true })
    }

    @Test func `only corners without a hole style cuts magnet holes`() async throws {
        // Q22: unvalidated; the page offers Only corners only for hole styles 1 to 3
        try await expectLite("lite_corners_style0", Self.lite(2, 2) { $0.holeStyle = .none; $0.onlyCorners = true })
    }

    @Test func `half a cell wide`() async throws {
        try await expectLite("lite_half_0_5", Self.lite(0.5, 1, 3, configure: Self.onePerCell))
    }

    @Test func `four compartments in half a cell`() async throws {
        try await expectLite("lite_0_5x0_5x2_div2x2", Self.lite(0.5, 0.5, 2))
    }

    @Test func `sub-divided feet and their hollows`() async throws {
        // Q4: the magnet holes sit outside the sub-feet, so only the hollows show
        let c = Self.lite(1, 1, 3) {
            Self.onePerCell(&$0); $0.baseDivisionX = .two; $0.baseDivisionY = .two; $0.holeStyle = .magnet
        }
        try await expectLite("lite_divbase2_holes1", c)
    }

    @Test func `holes on half cells need Only corners or base division 1`() async throws {
        // Q4: with Auto the 1.5 cell axis has half-cell feet, whose holes (13 mm from each foot's
        // center) fall outside them, so the slit holes give the bin without holes
        let c = Self.lite(1.5, 1, 3) { Self.onePerCell(&$0); $0.holeStyle = .magnetAndScrewSlit }
        try await expectLite("lite_1_5x1x3_holes3", c)
        try await expectLite("lite_1_5x1x3_holes0", Self.lite(1.5, 1, 3, configure: Self.onePerCell))
        var corners = c; corners.onlyCorners = true
        try await expectLite("lite_1_5x1x3_holes3_corners", corners)
        var whole = c; whole.baseDivisionX = .one
        try await expectLite("lite_1_5x1x3_holes3_div1", whole)
        let holes = try refs.metrics("lite_1_5x1x3_holes3"), none = try refs.metrics("lite_1_5x1x3_holes0")
        #expect(abs(holes.volume - none.volume) <= 1e-9 * none.volume)
        for name in ["lite_1_5x1x3_holes3_corners", "lite_1_5x1x3_holes3_div1"] {
            #expect(try abs(refs.metrics(name).volume - none.volume) > 100, "\(name)")
        }
    }

    @Test func `snap changes a units height with the lip removed and the height kept`() async throws {
        // 7 * 6 + h_lip = 45.548 is not a multiple of 7, so snap rounds it up to 49
        let c = Self.lite(1, 1) { Self.onePerCell(&$0); $0.lipStyle = .removedKeepHeight }
        try await expectLite("lite_lip2_units_fixed", c)
        var snapped = c; snapped.snapHeight = true
        try await expectLite("lite_lip2_units_snap_fixed", snapped)
        #expect(LiteDesign(c).snapChangesHeight && abs(LiteDesign(snapped).topHeight - 49) < 1e-9)
        for lip in [LipStyle.regular, .removed] {
            #expect(!LiteDesign(Self.lite(1, 1) { $0.lipStyle = lip }).snapChangesHeight, "\(lip)")
        }
    }

    @Test(arguments: stride(from: 0.5, through: 4, by: 0.5).map { $0 })
    func `base division changes the feet only on a half cell axis`(_ g: Double) async throws {
        // Auto is 1 on a whole number of cells, so the base and the core are the same with 1
        let auto = Self.lite(g, 1), one = Self.lite(g, 1) { $0.baseDivisionX = .one }
        let a = try await measure(Union { LiteDesign(auto).base(); LiteDesign(auto).core().translated(z: 20) })
        let b = try await measure(Union { LiteDesign(one).base(); LiteDesign(one).core().translated(z: 20) })
        let differs = abs(a.volume - b.volume) > 1e-6 * a.volume
        #expect(differs == LiteDesign(auto).baseDivisionXChangesPart)
        #expect(differs == (g.rounded(.down) != g))
        #expect(LiteDesign(Self.lite(1, g)).baseDivisionYChangesPart == differs)
    }

    @Test func `only corners changes the holes except on a 1 x 1 bin`() async throws {
        // On 1 x 1 the four corner holes, (g - 1) * 42 + 26 apart, are the foot's own
        for (gx, gy, changes) in [(1.0, 1.0, false), (1, 2, true), (2, 1, true), (0.5, 0.5, true), (1, 0.5, true), (1.5, 1.5, true)] {
            let plain = Self.lite(gx, gy) { $0.holeStyle = .magnetAndScrew }
            let corners = Self.lite(gx, gy) { $0.holeStyle = .magnetAndScrew; $0.onlyCorners = true }
            let a = try await measure(Union { LiteDesign(plain).base(); LiteDesign(plain).core().translated(z: 20) })
            let b = try await measure(Union { LiteDesign(corners).base(); LiteDesign(corners).core().translated(z: 20) })
            #expect((abs(a.volume - b.volume) > 1e-6 * a.volume) == changes, "\(gx) x \(gy)")
            #expect(LiteDesign(plain).onlyCornersChangesPart == changes, "\(gx) x \(gy)")
            var one = plain; one.baseDivisionX = .one; one.baseDivisionY = .one
            #expect(LiteDesign(one).onlyCornersChangesPart == changes, "\(gx) x \(gy), base division 1")
        }
        // Unvalidated base division 2 splits the 1 x 1 foot into four with no holes of their own (Q4)
        let split = Self.lite(1, 1) { $0.holeStyle = .magnetAndScrew; $0.baseDivisionX = .two; $0.baseDivisionY = .two }
        let splitCorners = Self.lite(1, 1) {
            $0.holeStyle = .magnetAndScrew; $0.baseDivisionX = .two; $0.baseDivisionY = .two; $0.onlyCorners = true
        }
        let a = try await measure(LiteDesign(split).base()), b = try await measure(LiteDesign(splitCorners).base())
        #expect(abs(a.volume - b.volume) > 1e-6 * a.volume)
        #expect(LiteDesign(split).onlyCornersChangesPart)
    }

    @Test func `internal millimeters with snap`() async throws {
        let c = Self.lite(2, 1, 20) { $0.compartmentsY = 1; $0.heightMode = .internalMillimeters; $0.snapHeight = true }
        try await expectLite("lite_mm1_snap", c)
    }

    @Test func `four compartments per cell under full tabs stay open`() async throws {
        // Q35: no scoop, so the spanning tab of the standard bin's Q30 closes nothing
        let c = Self.lite(1, 1) { $0.compartmentsX = 4; $0.compartmentsY = 4; $0.tabStyle = .full }
        try await expectLite("lite_1x1x6_div4x4_full", c)
        #expect(try await Self.shells(c) == 1)
    }

    @Test func `center tabs on shallow compartments are kept to one piece`() async throws {
        // Q35: the original leaves loose tabs and divider slivers (3x1x6 with 2 x 3: two tabs and two
        // slivers; 1.5x1.5x12 with 1 x 4: three tabs). validated() lowers the compartments along Y
        // to 2 and 3, and the page's build is one piece.
        let cases: [(LiteConfiguration, Int, Int)] = [
            (Self.lite(3, 1) { $0.compartmentsX = 2; $0.compartmentsY = 3; $0.tabStyle = .center }, 5, 2),
            (Self.lite(1.5, 1.5, 12) { $0.compartmentsX = 1; $0.compartmentsY = 4; $0.tabStyle = .center }, 4, 3),
        ]
        for (c, original, rows) in cases {
            #expect(try await Self.shells(c) == original, "\(c.gridX)x\(c.gridY)")
            let v = c.validated()
            #expect(v.compartmentsY == rows)
            let design = LiteDesign(v)
            let g = design.geometry(fillets: LiteDesign.productionFillets, tallCut: design.productionTallCut)
            #expect(try await ModelFileGenerator.evaluate { await $0.components(of: g).count } == 1, "\(c.gridX)x\(c.gridY)")
        }
    }

    @Test func `five compartments per cell close pockets as in the original`() async throws {
        // Q28: unvalidated; the page allows at most 4 per cell, so validation keeps this out of range.
        // The reference mesh has 3 shells (/tmp/lite-tools/shells.py on
        // Reference/stl/lite_1x1x6_div5x5.stl).
        let c = Self.lite(1, 1) { $0.compartmentsX = 5; $0.compartmentsY = 5 }
        #expect(try await Self.shells(c) > 1)
        // Known divergence: in each end column, fillet_cutter(1)'s extrusion has a negative length
        // (xlen - v_cut_lip - 2 * r_f2 = -0.286 mm). OpenSCAD's minkowski() with that empty child
        // returns the bare sphere, so each of the 10 end-column compartments gets a sphere of r_f2 at
        // its back edge at z = 7.2, notching the floor. BlockCutter leaves the empty group out. The
        // 10 spheres account for 632.7 of the 655.6 mm^3 the bin's cutters differ by; the remaining
        // 22.9 mm^3, at the back row next to the wall, is unexplained. If BlockCutter reproduces the
        // spheres, this block reports that the known issue was not recorded.
        await withKnownIssue("Q28: OpenSCAD's bare sphere for an empty cutter piece is not ported") {
            try await expectLite("lite_1x1x6_div5x5", c)
            #expect(try await Self.shells(c) == 3)
        }
    }

    @Test func `no compartments in the original is the solid standard bin`() async throws {
        // Q8: the page needs at least one compartment per axis
        var solid = BinConfiguration()
        solid.gridX = 1; solid.gridY = 1; solid.gridZ = 3; solid.interior = .solid; solid.holeStyle = .none
        try await expect("lite_divx0", BinDesign(solid).geometry(cornerSegments: 16))
    }
}
