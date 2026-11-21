import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityRebuilt

struct ProfilesTests {
    let d = Dimensions.standard
    let dh = 16.0

    @Test func `rounded rectangle matches OpenSCAD`() async throws {
        let actual = try await measure(roundedRectangle(length: 40, width: 20, height: 7, radius: 4))
        let problems = compare(actual, try ReferenceSet.containing().metrics("rounded_rectangle"), volumeTolerance: 0.01, boundsTolerance: 0.05)
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test func `base profile matches OpenSCAD`() async throws {
        let actual = try await measure(d.baseProfile().extruded(height: 10))
        let problems = compare(actual, try ReferenceSet.containing().metrics("profile_base"), volumeTolerance: 0.01, boundsTolerance: 0.05)
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test func `wall profile matches OpenSCAD`() async throws {
        let actual = try await measure(d.wallProfile(height: dh).extruded(height: 10))
        let problems = compare(actual, try ReferenceSet.containing().metrics("profile_wall"), volumeTolerance: 1e-4, boundsTolerance: 0.05)
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test func `wall profile at dWall 1.6 matches OpenSCAD`() async throws {
        var wide = Dimensions.standard
        wide.dWall = 1.6
        let actual = try await measure(wide.wallProfile(height: dh).extruded(height: 10))
        let problems = compare(actual, try ReferenceSet.containing().metrics("profile_wall_dw16"), volumeTolerance: 1e-4, boundsTolerance: 0.05)
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test func `wall sub-profile matches OpenSCAD`() async throws {
        try await expectMatchesReference("profile_wall_sub", d.wallSubProfile(height: dh).extruded(height: 10))
    }

    // The vase's profile_wall_sub_sub override puts nozzle * 2 where the utility file has
    // d_wall / 2, so OpenSCAD's profile with d_wall = 2.4 is the vase profile for a 0.6 nozzle.
    @Test func `wall profile with a 1.2 mm inner wall matches OpenSCAD with d_wall 2.4`() async throws {
        try await expectMatchesReference("profile_wall_inner12", d.wallProfile(height: dh, innerWall: 1.2).extruded(height: 10))
    }

    @Test func `wall sub-profile with a 1.2 mm inner wall matches OpenSCAD with d_wall 2.4`() async throws {
        try await expectMatchesReference("profile_wall_sub_inner12", d.wallSubProfile(height: dh, innerWall: 1.2).extruded(height: 10))
    }

    @Test func `the default inner wall is half of dWall`() async throws {
        let a = try await measure(d.wallProfile(height: dh).extruded(height: 10))
        let b = try await measure(d.wallProfile(height: dh, innerWall: d.dWall / 2).extruded(height: 10))
        #expect(a.volume == b.volume)
    }

    @Test func `lipless wall profile matches OpenSCAD`() async throws {
        let actual = try await measure(d.lipelessWallProfile(height: dh).extruded(height: 10))
        let problems = compare(actual, try ReferenceSet.containing().metrics("profile_wall2"), volumeTolerance: 0.01, boundsTolerance: 0.05)
        #expect(problems.isEmpty, "\(problems)")
    }
}
