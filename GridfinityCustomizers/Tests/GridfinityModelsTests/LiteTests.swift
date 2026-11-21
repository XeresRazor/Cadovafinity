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
}
