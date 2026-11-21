import Testing
import Cadova
import GridfinityTestSupport

struct SectionTests {
    /// A 10 x 10 x 4 tube with 1 mm walls, centered, cut through its +X wall by a 0.001 mm slit
    /// at y = 0 to 0.001 from z = -1 up.
    static let tube: any Geometry3D = Box([10, 10, 4]).aligned(at: .center).subtracting {
        Box([8, 8, 5]).aligned(at: .center)
        Box([10, 0.001, 10]).translated(z: -1)
    }

    static let probes = [
        SectionProbe(axis: "x", at: 0.0005, from: 3, to: 6),   // through the slit
        SectionProbe(axis: "x", at: 2, from: 3, to: 6),        // through the +X wall beside it
        SectionProbe(axis: "y", at: 4.5, from: -1, to: 1),     // along the +X wall, across the slit
    ]

    // The band that stands in for a probe line is 2e-4 mm wide; Manifold's cross-section
    // coordinates are exact to about 1e-8 mm, so a length is good to about 1e-4 mm.
    static func length(_ s: LayerSection, _ i: Int) -> Double { s.probes[i].length ?? .nan }

    @Test func `below the slit the tube is a ring`() async throws {
        let s = try await measureSection(Self.tube, atZ: -1.5, probes: Self.probes)
        #expect(abs(s.area - 36) < 1e-5)
        #expect(s.loops == 2)
        #expect(abs(Self.length(s, 0) - 1) < 1e-4)
        #expect(abs(Self.length(s, 1) - 1) < 1e-4)
        #expect(abs(Self.length(s, 2) - 2) < 1e-4)
    }

    @Test func `the slit opens the ring`() async throws {
        let s = try await measureSection(Self.tube, atZ: 0.5, probes: Self.probes)
        #expect(abs(s.area - 35.999) < 1e-5)
        #expect(s.loops == 1)
        #expect(abs(Self.length(s, 0)) < 1e-4)
        #expect(abs(Self.length(s, 1) - 1) < 1e-4)
        #expect(abs(Self.length(s, 2) - 1.999) < 1e-4)
    }

    @Test func `an empty section has no area and no loops`() async throws {
        let s = try await measureSection(Self.tube, atZ: 10)
        #expect(s.area == 0 && s.loops == 0)
    }
}
