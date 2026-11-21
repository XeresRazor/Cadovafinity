import Testing
import Foundation
import Cadova
import GridfinityTestSupport
@testable import GridfinityRebuilt

/// The fillet spike. Run with
/// `GRIDFINITY_SPIKE=1 swift test --skip-update --no-parallel --filter FilletSpike`.
/// Each timing is a fresh `ModelFileGenerator.evaluate` that measures bounds and volume, so the
/// whole tree is built. CPU time is the process's user plus system time over the run.
struct FilletSpikeTests {
    static let enabled = ProcessInfo.processInfo.environment["GRIDFINITY_SPIKE"] == "1"
    let refs = ReferenceSet.containing()

    func time(_ g: any Geometry3D) async throws -> (wall: Double, cpu: Double, volume: Double) {
        let cpu0 = processCPUSeconds()
        var volume = 0.0
        let wall = try await ContinuousClock().measure {
            volume = try await ModelFileGenerator.evaluate { e in
                _ = await e.bounds(of: g)
                return await e.measurements(of: g).volume
            }
        }
        let w = Double(wall.components.seconds) + Double(wall.components.attoseconds) / 1e18
        return (w, processCPUSeconds() - cpu0, volume)
    }

    @Test(.enabled(if: enabled)) func `accuracy and time per case`() async throws {
        for (name, pieces, radius) in MinkowskiTests.cases {
            let exact = minkowskiSum(pieces, sphereRadius: radius, segments: 64)
            let offset = Union { for p in pieces { p.vertices.convexHull() } }.offset(amount: radius, style: .round)
            for (label, g) in [("exact", exact), ("offset", offset)] {
                let sd = try await symmetricDifferenceVolume(g, against: refs.stlURL(name))
                let t = try await time(g.withSegmentation(count: 64))
                print("SPIKE | \(name) | \(label) | symdiff \(sd) mm^3 | wall \(t.wall) s | cpu \(t.cpu) s")
            }
        }
    }

    /// The stand-in for the largest bin the page is likely to allow: a 6 x 6 floor block (251 mm
    /// square, 36.9 mm tall from z = 5.1) minus a 12 x 12 grid (21 mm pitch) of cutters, each the
    /// spike's scoop piece (fillet radius 2.799) and its tab pieces (2.8), turned into the bin frame
    /// with rotate([90, 0, -90]). With `distinct`, each cutter's pieces are moved before the sum, so
    /// no two hulls are equal and Cadova's cache cannot share them; without it the cutters are
    /// copies, as the identical interior compartments of a real bin are.
    func syntheticBin(distinct: Bool, settings: FilletSettings) -> any Geometry3D {
        @Sendable func cutter(_ shift: Vector3D) -> any Geometry3D {
            Union {
                FilletedPieces(pieces: [MinkowskiTests.scoopPiece.translated(by: shift)], radius: 2.799, settings: settings)
                FilletedPieces(pieces: MinkowskiTests.tabPieces.map { $0.translated(by: shift) }, radius: 2.8, settings: settings)
            }
            .rotated(x: 90°, z: -90°)
        }
        let shared = cutter(.zero)
        return Box([251, 251, 36.9]).aligned(at: .centerXY).translated(z: 5.1).subtracting {
            for i in 0..<12 {
                for j in 0..<12 {
                    let x = -115.5 + 21 * Double(i), y = -115.5 + 21 * Double(j)
                    if distinct {
                        // local (u, v, w) maps to world (-w, -u, v): a world shift (x, y) is local (-y, 0, -x)
                        cutter(Vector3D(-y, 0, -x)).translated(z: 7.2)
                    } else {
                        shared.translated(x: x, y: y, z: 7.2)
                    }
                }
            }
        }
    }

    @Test(.enabled(if: enabled)) func `synthetic largest bin`() async throws {
        let variants: [(String, FilletSettings)] = [
            ("exact, 64 segments", FilletSettings(construction: .exact, segments: 64)),
            ("exact, Cadova default segmentation", FilletSettings(construction: .exact)),
            ("exact, 45 segments (OpenSCAD $fa 8, $fs 0.25)", FilletSettings(construction: .exact, segments: 45)),
            ("offset, Cadova default segmentation", FilletSettings(construction: .offset)),
        ]
        for (label, settings) in variants {
            for distinct in [false, true] {
                let t = try await time(syntheticBin(distinct: distinct, settings: settings))
                print("SPIKE BIN | \(label) | distinct \(distinct) | wall \(t.wall) s | cpu \(t.cpu) s | volume \(t.volume)")
            }
        }
        print("SPIKE | Cadova default count for r 2.8: \(Segmentation.defaults.segmentCount(circleRadius: 2.8))")
    }
}
