import Foundation
import Testing
import Cadova
import GridfinityTestSupport
@testable import GridfinityRebuilt

struct SymmetricDifferenceTests {
    let refs = ReferenceSet.containing()

    @Test func `identical geometry has near-zero symmetric difference`() async throws {
        let d = Dimensions.standard
        let v = try await symmetricDifferenceVolume(d.blockBaseSolid(), against: refs.stlURL("block_base_solid"))
        #expect(v < 0.01, "symmetric difference \(v) mm^3")
    }

    @Test func `a 0_2 mm change is detected`() async throws {
        var d = Dimensions.standard
        d.rFo1 += 0.2   // grows the base's outer corner radius
        let v = try await symmetricDifferenceVolume(d.blockBaseSolid(), against: refs.stlURL("block_base_solid"))
        #expect(v > 0.5, "expected a visible difference, got \(v) mm^3")
    }
}

struct ReferenceResolutionTests {
    @Test func `expectMatchesReference resolves references from the caller without an argument`() async throws {
        try await expectMatchesReference("block_base_solid", Dimensions.standard.blockBaseSolid())
    }

    @Test func `containing(file:) resolves the package that holds the given path`() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("fakepkg-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        try fm.createDirectory(at: root.appendingPathComponent("Reference"), withIntermediateDirectories: true)
        try fm.createDirectory(at: root.appendingPathComponent("Tests/FakeTests"), withIntermediateDirectories: true)
        try Data("// fake".utf8).write(to: root.appendingPathComponent("Package.swift"))
        let json = #"{"only_here": {"volume": 1.0, "min": [0,0,0], "max": [1,1,1]}}"#
        try Data(json.utf8).write(to: root.appendingPathComponent("Reference/reference.json"))

        let fake = ReferenceSet.containing(file: root.appendingPathComponent("Tests/FakeTests/X.swift").path)
        #expect(fake.packageDirectory.standardizedFileURL.resolvingSymlinksInPath()
                == root.standardizedFileURL.resolvingSymlinksInPath())
        #expect(try fake.metrics("only_here").volume == 1.0)
        #expect(throws: ReferenceError.self) { try fake.metrics("block_base_solid") }

        let ours = ReferenceSet.containing()
        #expect(ours.packageDirectory.standardizedFileURL != fake.packageDirectory.standardizedFileURL)
        #expect(throws: ReferenceError.self) { try ours.metrics("only_here") }
    }
}

struct InvalidMeshDetectionTests {
    /// The six faces of an axis-aligned cube with edge `size` and corner `origin`, outward-facing.
    static func cubeFaces(size s: Double, origin o: Vector3D = [0, 0, 0]) -> [[Vector3D]] {
        let p = { (x: Double, y: Double, z: Double) in Vector3D(x * s, y * s, z * s) + o }
        return [
            [p(0, 0, 0), p(0, 1, 0), p(1, 1, 0), p(1, 0, 0)],
            [p(0, 0, 1), p(1, 0, 1), p(1, 1, 1), p(0, 1, 1)],
            [p(0, 0, 0), p(1, 0, 0), p(1, 0, 1), p(0, 0, 1)],
            [p(0, 1, 0), p(0, 1, 1), p(1, 1, 1), p(1, 1, 0)],
            [p(0, 0, 0), p(0, 0, 1), p(0, 1, 1), p(0, 1, 0)],
            [p(1, 0, 0), p(1, 1, 0), p(1, 1, 1), p(1, 0, 1)],
        ]
    }

    static func asciiSTL(_ faces: [[Vector3D]]) -> String {
        var s = "solid cube\n"
        for f in faces {
            for i in 1..<(f.count - 1) {
                s += "facet normal 0 0 0\nouter loop\n"
                for v in [f[0], f[i], f[i + 1]] { s += "vertex \(v.x) \(v.y) \(v.z)\n" }
                s += "endloop\nendfacet\n"
            }
        }
        return s + "endsolid cube\n"
    }

    @Test func `negative symmetric differences are invalid`() {
        #expect(symmetricDifferenceIsValid(0))
        #expect(symmetricDifferenceIsValid(1.2e-5))
        #expect(symmetricDifferenceIsValid(-1e-4))
        #expect(symmetricDifferenceIsValid(-1e-3))
        #expect(!symmetricDifferenceIsValid(-0.0011))
        #expect(!symmetricDifferenceIsValid(-0.016))
        #expect(!symmetricDifferenceIsValid(-7000))
    }

    /// A cube with every face reversed (negative volume) beside a valid reference cube gives a
    /// negative symmetric difference. The reference metrics are the inverted cube's own, so the
    /// volume and bounds checks pass and the only issue is the invalid-mesh one.
    @Test func `expectMatchesReference fails on an inverted mesh`() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("invalidmesh-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        try fm.createDirectory(at: root.appendingPathComponent("Reference/stl"), withIntermediateDirectories: true)
        try Data(Self.asciiSTL(Self.cubeFaces(size: 10)).utf8)
            .write(to: root.appendingPathComponent("Reference/stl/cube.stl"))

        let inverted = Mesh(faces: Self.cubeFaces(size: 20, origin: [50, 0, 0]).map { Array($0.reversed()) },
                            name: "InvalidMeshDetectionTests.inverted")
        let m = try await measure(inverted)
        #expect(m.volume < 0)
        let json = #"{"cube": {"volume": \#(m.volume), "min": [\#(m.min.x), \#(m.min.y), \#(m.min.z)], "#
            + #""max": [\#(m.max.x), \#(m.max.y), \#(m.max.z)]}}"#
        try Data(json.utf8).write(to: root.appendingPathComponent("Reference/reference.json"))
        let refs = ReferenceSet(packageDirectory: root)

        let v = try await symmetricDifferenceVolume(inverted, against: refs.stlURL("cube"))
        #expect(v < lowestValidSymmetricDifference, "symmetric difference \(v) mm^3")

        try await withKnownIssue("the inverted cube is an invalid mesh") {
            try await expectMatchesReference("cube", inverted, references: refs)
        } matching: { issue in
            issue.comments.contains { $0.rawValue.contains("negative symmetric difference: invalid mesh") }
        }

        let valid = Mesh(faces: Self.cubeFaces(size: 10), name: "InvalidMeshDetectionTests.valid")
        let w = try await symmetricDifferenceVolume(valid, against: refs.stlURL("cube"))
        #expect(symmetricDifferenceIsValid(w) && w <= defaultSymmetricDifferenceTolerance, "valid cube: \(w) mm^3")
    }
}
