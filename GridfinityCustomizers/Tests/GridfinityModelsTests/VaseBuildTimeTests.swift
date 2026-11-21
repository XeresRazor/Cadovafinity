import Testing
import Foundation
import Cadova
@testable import GridfinityModels

/// Opt-in native build-time benchmark of the vase parts. Run from `GridfinityCustomizers/` with
/// `GRIDFINITY_BENCH=1 swift test --skip-update --no-parallel --filter VaseBuildTime`, and in a
/// release build with `-c release -Xswiftc -enable-testing` added (the flag lets `@testable`
/// imports compile in release).
/// Production geometry (Cadova's default segmentation), a fresh evaluation per run, bounds and
/// volume measured so the whole tree is built; wall time from `ContinuousClock` and the
/// process's CPU time over all threads. Each run also times the download on its own: a fresh
/// `ModelFileGenerator` build of the part, as the page names and colors it, written to 3MF data
/// in memory, with the triangle count and the 3MF size.
struct VaseBuildTimeTests {
    struct Case: Sendable {
        var label: String
        var configuration: VaseConfiguration
        var base = false
    }

    static func bin(_ gx: Int, _ gy: Int, units: Double, compartments: Int, nozzle: Double = 0.6,
                    layer: Double = 0.35, tab: VaseTabStyle = .continuous, raw: Bool = false) -> VaseConfiguration {
        var c = VaseConfiguration()
        c.gridX = gx; c.gridY = gy; c.gridZ = units; c.compartments = compartments
        c.nozzle = nozzle; c.layer = layer; c.tabStyle = tab
        return raw ? c : c.validated()
    }

    /// Divider slabs of a configuration.
    static func slabs(_ c: VaseConfiguration) -> Int {
        VaseGeometry(c).slabIndices.count * max(c.compartments - 1, 0)
    }

    /// The validated bin with the most divider slabs on the largest grid: layer heights 0.1 to 0.6
    /// in steps of 0.005 (line width the larger of the layer and 0.25), heights 2 to 12 units in
    /// steps of 0.25, the most compartments, ties to the larger compartment count. `compartments`
    /// restricts it to bins with that many compartments, `height` to bins of that many units.
    static func mostSlabs(tab: VaseTabStyle, compartments: Int? = nil, height: Double? = nil) -> VaseConfiguration {
        let g = VaseLimits.gridSize.upperBound, n = VaseLimits.compartments.upperBound
        var best = VaseConfiguration(), key = (-1, -1)
        for li in 0...100 {
            let layer = 0.1 + Double(li) * 0.005
            for ui in 0...40 {
                let units = 2 + Double(ui) * 0.25
                let c = bin(g, g, units: units, compartments: n, nozzle: max(layer, 0.25), layer: layer, tab: tab)
                if let compartments, c.compartments != compartments { continue }
                if let height, c.gridZ != height { continue }
                let k = (slabs(c), c.compartments)
                if k > key { key = k; best = c }
            }
        }
        return best
    }

    static func describe(_ c: VaseConfiguration) -> String {
        "\(c.gridX)x\(c.gridY)x\(c.gridZ), \(c.compartments) compartments, layer \(String(format: "%.3f", c.layer)), nozzle \(c.nozzle), \(c.tabStyle)"
    }

    /// The standard list, validated. The corners use the maxima of `VaseLimits`, so they stay the
    /// corners when a limit changes.
    static var cases: [Case] {
        let g = VaseLimits.gridSize.upperBound, u = VaseLimits.unitsHeight.upperBound
        let n = VaseLimits.compartments.upperBound, lo = VaseLimits.layer.lowerBound
        let nMin = VaseLimits.nozzle.lowerBound, nMax = VaseLimits.nozzle.upperBound
        let perCell = VaseLimits.compartmentsPerCell
        var noFloor = bin(g, g, units: u, compartments: n, nozzle: nMin, layer: lo)
        noFloor.bottomLayers = 0
        var thickFloor = bin(g, g, units: u, compartments: n, nozzle: nMin, layer: lo)
        thickFloor.bottomLayers = VaseLimits.bottomLayers.upperBound
        // The slowest download measured end to end: 5 compartments in an internal height of
        // 72.8 mm (the most slabs at layer 0.1 under the cap)
        var inside = VaseConfiguration()
        inside.gridX = g; inside.gridY = g; inside.heightMode = .internalMillimeters; inside.gridZ = 72.8
        inside.compartments = n; inside.nozzle = nMin; inside.layer = lo; inside.tabStyle = .broken
        // The tallest bin: Overall height without the lip, snapped up to 86 mm
        var lipless = inside
        lipless.heightMode = .externalMillimeters; lipless.gridZ = VaseLimits.externalHeight.upperBound
        lipless.lip = false; lipless.pinch = false; lipless.snapHeight = true
        var thickBase = bin(1, 1, units: 6, compartments: 1, nozzle: nMax, layer: 0.6)
        thickBase.bottomLayers = VaseLimits.bottomLayers.upperBound
        thickBase = thickBase.validated()
        let gu = "\(g)x\(g)x\(Int(u))"
        return [
            Case(label: "1x1x6, 2 compartments (default)", configuration: VaseConfiguration()),
            Case(label: "2x1x6, \(2 * perCell) compartments, broken", configuration: bin(2, 1, units: 6, compartments: 2 * perCell, tab: .broken)),
            Case(label: "1x1x6, \(perCell) compartments, broken, nozzle \(nMax), layer 0.6",
                 configuration: bin(1, 1, units: 6, compartments: perCell, nozzle: nMax, layer: 0.6, tab: .broken)),
            Case(label: "1x1x\(Int(u)), \(perCell) compartments, broken, nozzle \(nMax), layer \(lo)",
                 configuration: bin(1, 1, units: u, compartments: perCell, nozzle: nMax, layer: lo, tab: .broken)),
            Case(label: "3x3x6, 6 compartments, auto", configuration: bin(3, 3, units: 6, compartments: 6, tab: .auto)),
            Case(label: "1x1x\(Int(u)), \(perCell) compartments, layer \(lo)", configuration: bin(1, 1, units: u, compartments: perCell, nozzle: nMin, layer: lo)),
            Case(label: "\(gu), 1 compartment, layer \(lo)", configuration: bin(g, g, units: u, compartments: 1, nozzle: nMin, layer: lo)),
            Case(label: "\(gu), \(n) compartments, layer \(lo)", configuration: bin(g, g, units: u, compartments: n, nozzle: nMin, layer: lo)),
            Case(label: "\(gu), \(n) compartments, layer \(lo), broken", configuration: bin(g, g, units: u, compartments: n, nozzle: nMin, layer: lo, tab: .broken)),
            Case(label: "\(gu), \(n) compartments, layer \(lo), nozzle \(nMax)", configuration: bin(g, g, units: u, compartments: n, nozzle: nMax, layer: lo)),
            Case(label: "\(gu), \(n) compartments, layer \(lo), no floor", configuration: noFloor),
            Case(label: "\(gu), \(n) compartments, layer \(lo), 10 bottom layers", configuration: thickFloor),
            Case(label: "\(g)x\(g), internal height 72.8 mm, \(n) compartments, layer \(lo), broken", configuration: inside.validated()),
            Case(label: "\(g)x\(g), overall height \(VaseLimits.externalHeight.upperBound) mm, no lip, snap, \(n) compartments, layer \(lo), broken",
                 configuration: lipless.validated()),
            Case(label: "\(gu), \(n) compartments, layer 0.35", configuration: bin(g, g, units: u, compartments: n)),
            Case(label: "\(gu), \(n) compartments, layer 0.6, nozzle \(nMax)", configuration: bin(g, g, units: u, compartments: n, nozzle: nMax, layer: 0.6)),
            Case(label: "most slabs: " + describe(mostSlabs(tab: .continuous)), configuration: mostSlabs(tab: .continuous)),
            Case(label: "most slabs: " + describe(mostSlabs(tab: .broken)), configuration: mostSlabs(tab: .broken)),
            Case(label: "most slabs at \(n) compartments: " + describe(mostSlabs(tab: .continuous, compartments: n)),
                 configuration: mostSlabs(tab: .continuous, compartments: n)),
            Case(label: "most slabs at \(n) compartments: " + describe(mostSlabs(tab: .broken, compartments: n)),
                 configuration: mostSlabs(tab: .broken, compartments: n)),
            Case(label: "most slabs at \(Int(u)) units: " + describe(mostSlabs(tab: .broken, height: u)),
                 configuration: mostSlabs(tab: .broken, height: u)),
            Case(label: "base", configuration: VaseConfiguration(), base: true),
            Case(label: "base, line 0.25", configuration: bin(1, 1, units: 6, compartments: 1, nozzle: 0.25, layer: 0.1), base: true),
            Case(label: "base, line \(nMax)", configuration: bin(1, 1, units: 6, compartments: 1, nozzle: nMax, layer: 0.6), base: true),
            Case(label: "base, line \(nMax), layer 0.6, \(VaseLimits.bottomLayers.upperBound) bottom layers requested (\(thickBase.bottomLayers) built)",
                 configuration: thickBase, base: true),
        ]
    }

    /// Extra cases from `GRIDFINITY_VASE_EXTRA`: semicolon separated
    /// `gx,gy,units,compartments,layer[,nozzle[,tab]]` (nozzle defaults to the larger of the layer
    /// and 0.25, tab is the raw `VaseTabStyle`, default continuous), unvalidated;
    /// `GRIDFINITY_EXTRA_ONLY=1` skips the standard list.
    static var extraCases: [Case] {
        guard let s = ProcessInfo.processInfo.environment["GRIDFINITY_VASE_EXTRA"] else { return [] }
        return s.split(separator: ";").compactMap { item in
            let f = item.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard f.count >= 5 else { return nil }
            let nozzle = f.count > 5 ? f[5] : max(f[4], 0.25)
            guard let tab = VaseTabStyle(rawValue: f.count > 6 ? Int(f[6]) : 0) else { return nil }
            return Case(label: "extra \(item)",
                        configuration: bin(Int(f[0]), Int(f[1]), units: f[2], compartments: Int(f[3]),
                                           nozzle: nozzle, layer: f[4], tab: tab, raw: true))
        }
    }

    static func cpuSeconds() -> Double {
        var t = timespec()
        clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t)
        return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9
    }

    static func seconds(_ d: Duration) -> Double {
        Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18
    }

    struct Result {
        var wall: Double, cpu: Double, volume: Double, bounds: BoundingBox3D?
        var exportWall: Double, exportCPU: Double, triangles: Int, bytes: Int
    }

    func run(_ c: Case) async throws -> Result {
        let design = VaseDesign(c.configuration)
        let g = c.base ? design.placedBase() : design.placedBin()
        var volume = 0.0
        var bounds: BoundingBox3D?
        let cpuStart = Self.cpuSeconds()
        let wall = try await ContinuousClock().measure {
            (bounds, volume) = try await ModelFileGenerator.evaluate { evaluator in
                let b = await evaluator.bounds(of: g)
                return (b, await evaluator.measurements(of: g).volume)
            }
        }
        let cpu = Self.cpuSeconds() - cpuStart
        // The download: build and 3MF export, as the page's model does it
        var triangles = 0, bytes = 0
        let name = c.base ? "Vase base" : "Vase bin"
        let exportStart = Self.cpuSeconds()
        let exportWall = try await ContinuousClock().measure {
            let file = try await ModelFileGenerator.build(named: name, options: .format3D(.threeMF)) {
                g.inPart(name: name, color: VaseInput.defaults.color)
            }
            bytes = try await file.data().count
        }
        let exportCPU = Self.cpuSeconds() - exportStart
        triangles = try await ModelFileGenerator.evaluate { await $0.measurements(of: g).triangleCount }
        return Result(wall: Self.seconds(wall), cpu: cpu, volume: volume, bounds: bounds,
                      exportWall: Self.seconds(exportWall), exportCPU: exportCPU, triangles: triangles, bytes: bytes)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["GRIDFINITY_BENCH"] == "1"))
    func `native vase build times`() async throws {
        let runs = Int(ProcessInfo.processInfo.environment["GRIDFINITY_RUNS"] ?? "3") ?? 3
        let only = ProcessInfo.processInfo.environment["GRIDFINITY_EXTRA_ONLY"] == "1"
        for c in (only ? [] : Self.cases) + Self.extraCases {
            var results: [Result] = []
            for _ in 0..<runs {
                let r = try await run(c)
                results.append(r)
                if r.wall > 120 { break }
            }
            let wall = results.map(\.wall).sorted()[results.count / 2]
            let cpu = results.map(\.cpu).sorted()[results.count / 2]
            let slabs = c.base ? 0 : Self.slabs(c.configuration)
            let exportWall = results.map(\.exportWall).sorted()[results.count / 2]
            let exportCPU = results.map(\.exportCPU).sorted()[results.count / 2]
            let all = results.map { String(format: "%.2f/%.2f", $0.wall, $0.cpu) }.joined(separator: " ")
            let exports = results.map { String(format: "%.2f/%.2f", $0.exportWall, $0.exportCPU) }.joined(separator: " ")
            let b = results.last?.bounds.map { "\($0.minimum) \($0.maximum)" } ?? "empty"
            let size = String(format: "%.2f", Double(results.last?.bytes ?? 0) / 1e6)
            print("BENCH | \(c.label) | built with \(c.configuration.compartments) compartments | slabs \(slabs) | wall \(String(format: "%.2f", wall)) s | cpu \(String(format: "%.2f", cpu)) s | runs \(all) | download wall \(String(format: "%.2f", exportWall)) s | download cpu \(String(format: "%.2f", exportCPU)) s | download runs \(exports) | triangles \(results.last?.triangles ?? 0) | 3mf \(size) MB | volume \(String(format: "%.1f", results.last?.volume ?? 0)) | bounds \(b)")
        }
    }
}
