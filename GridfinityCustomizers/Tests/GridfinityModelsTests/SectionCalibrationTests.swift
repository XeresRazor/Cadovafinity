import Testing
import Cadova
import GridfinityTestSupport

struct SectionCalibrationTests {
    let refs = ReferenceSet.containing()

    /// The tube of calib_tube_slit in Reference/generate.py: a 10 x 10 x 4 tube with 1 mm walls,
    /// centered, cut through its +X wall by a 0.001 mm slit at y = 0 to 0.001 from z = -1 up.
    static let tube: any Geometry3D = Box([10, 10, 4]).aligned(at: .center).subtracting {
        Box([8, 8, 5]).aligned(at: .center)
        Box([10, 0.001, 10]).translated(z: -1)
    }

    @Test func `the recorded sections of the calibration tube are the hand values`() throws {
        let s = try refs.sections("calib_tube_slit")
        #expect(s.count == 2)
        #expect(abs(s[0].area - 36) < 1e-6 && s[0].loops == 2)
        #expect(abs(s[1].area - 35.999) < 1e-6 && s[1].loops == 1)
        #expect(s[1].probes.map { (($0.length ?? .nan) * 1e6).rounded() / 1e6 } == [0, 1, 1.999])
    }

    @Test func `the Swift tube matches the OpenSCAD tube section by section`() async throws {
        try await expectSectionsMatchReference("calib_tube_slit", Self.tube, references: refs)
        try await expectMatchesReference("calib_tube_slit", Self.tube, references: refs)
    }
}
