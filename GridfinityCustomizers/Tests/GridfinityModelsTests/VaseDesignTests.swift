import Testing
import Cadova
import GridfinityRebuilt
import GridfinityTestSupport
@testable import GridfinityModels

/// The vase parts as the downloads place them: each with its lowest point on the bed.
struct VaseDesignTests {
    let refs = VaseReference.refs

    func expectClose(_ a: Vector3D, _ b: Vector3D, _ what: String, limit: Double = 1e-9) {
        #expect(abs(a.x - b.x) <= limit && abs(a.y - b.y) <= limit && abs(a.z - b.z) <= limit, "\(what): \(a) vs \(b)")
    }

    func expectSameVolume(_ a: Double, _ b: Double, _ what: String) {
        #expect(abs(a - b) <= 1e-9 * abs(b), "\(what): \(a) vs \(b)")
    }

    @Test func `the default bin stands on the bed`() async throws {
        let design = VaseDesign(VaseConfiguration())
        #expect(design.binFloorZ == 0)
        let placed = try await measure(design.placedBin())
        let unplaced = try await measure(design.geometry.bin())
        #expect(abs(placed.min.z) <= 1e-9)
        expectClose(placed.min, unplaced.min - Vector3D(0, 0, design.binFloorZ), "min")
        expectClose(placed.max, unplaced.max - Vector3D(0, 0, design.binFloorZ), "max")
        expectSameVolume(placed.volume, unplaced.volume, "volume")
        // The lip's top, below height + hBase because of the stacking clearance and the fillet.
        let reference = try refs.metrics("vase_default")
        #expect(abs(placed.max.z - reference.max.z) <= 0.05, "\(placed.max.z) vs \(reference.max.z)")
    }

    @Test func `a bin without bottom layers stands on the bed`() async throws {
        var c = VaseConfiguration()
        c.bottomLayers = 0
        let design = VaseDesign(c)
        #expect(abs(design.binFloorZ - (c.layer + 0.01)) <= 1e-12)
        let placed = try await measure(design.placedBin())
        let unplaced = try await measure(design.geometry.bin())
        #expect(abs(placed.min.z) <= 1e-9, "\(placed.min.z)")
        expectClose(placed.min, unplaced.min - Vector3D(0, 0, design.binFloorZ), "min")
        expectClose(placed.max, unplaced.max - Vector3D(0, 0, design.binFloorZ), "max")
        expectSameVolume(placed.volume, unplaced.volume, "volume")
    }

    @Test(arguments: [VaseBaseStyle.all, .none])
    func `the base stands upright on the bed`(_ style: VaseBaseStyle) async throws {
        var c = VaseConfiguration()
        c.baseStyle = style
        let design = VaseDesign(c)
        let placed = try await measure(design.placedBase())
        let unplaced = try await measure(design.geometry.base())
        let top = design.geometry.d.hBase + (style == .none ? 0 : design.geometry.dBottom)
        #expect(abs(placed.min.z) <= 1e-9, "\(placed.min.z)")
        #expect(abs(placed.max.z - top) <= 1e-9, "\(placed.max.z) vs \(top)")
        expectSameVolume(placed.volume, unplaced.volume, "volume")
    }
}
