import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityRebuilt

struct BinCutTests {
    let refs = ReferenceSet.containing()
    let d = Dimensions.standard

    func expectShell(_ name: String, _ bin: BinGeometry, _ cutting: any Geometry3D,
                     sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await expectMatchesReference(name, bin.shell(cutting: cutting, cornerSegments: 16),
                                         references: refs, sourceLocation: sourceLocation)
    }

    @Test func `equal compartments in a 2x1x3 bin`() async throws {
        let bin = BinGeometry(gridX: 2, gridY: 1, height: d.binHeight(3))
        try await expectShell("init_cutequal_2x1x3", bin, bin.cutEqual(countX: 2, countY: 1, tab: 1, scoop: 1))
    }
    @Test func `full tabs without scoops in a 3x2x6 bin`() async throws {
        let bin = BinGeometry(gridX: 3, gridY: 2, height: d.binHeight(6))
        try await expectShell("init_cutequal_3x2x6_tab0", bin, bin.cutEqual(countX: 3, countY: 2, tab: 0, scoop: 0))
    }
    @Test func `lipless compartments`() async throws {
        let bin = BinGeometry(gridX: 2, gridY: 1, height: d.binHeight(3), lipStyle: .removed)
        try await expectShell("init_cutequal_lipless", bin, bin.cutEqual(countX: 2, countY: 1))
    }
    @Test func `cut clamps like clp`() async throws {
        let bin = BinGeometry(gridX: 2, gridY: 1, height: d.binHeight(3))
        try await expectShell("init_cut_clamped", bin, bin.cut(x: -0.5, y: 0, w: 5, h: 1, tab: 5, scoop: 1))
    }
    @Test func `cylinders along X, Y and Z`() async throws {
        let x = BinGeometry(gridX: 2, gridY: 1, height: d.binHeight(6))
        try await expectShell("init_cyl_x", x, x.cutCylinders(countX: 2, countY: 1, diameter: 12, cylinderHeight: 10, depth: 1, orientation: 0))
        let y = BinGeometry(gridX: 1, gridY: 2, height: d.binHeight(6))
        try await expectShell("init_cyl_y", y, y.cutCylinders(countX: 1, countY: 3, diameter: 8, cylinderHeight: 15, depth: 2, orientation: 1))
        let z = BinGeometry(gridX: 2, gridY: 2, height: d.binHeight(6))
        try await expectShell("init_cyl_z", z, z.cutCylinders(countX: 3, countY: 2, diameter: 10, cylinderHeight: 5, depth: 2, orientation: 2))
    }
    @Test func `cylinders follow the internal block height`() async throws {
        let bin = BinGeometry(gridX: 2, gridY: 2, height: d.binHeight(6), internalHeight: 12)
        try await expectShell("init_cyl_internal", bin, bin.cutCylinders(countX: 2, countY: 2, diameter: 10, cylinderHeight: 3, depth: 1, orientation: 2))
    }
}
