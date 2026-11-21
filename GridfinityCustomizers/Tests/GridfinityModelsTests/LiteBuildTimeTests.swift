import Testing
import Foundation
import Cadova
import GridfinityRebuilt
import GridfinityTestSupport
@testable import GridfinityModels

/// Opt-in native build-time benchmark of the lite bin. Run from `GridfinityCustomizers/` with
/// `GRIDFINITY_BENCH=1 swift test --skip-update -c release -Xswiftc -enable-testing --no-parallel --filter LiteBuildTime`.
/// Each case is timed as a build (bounds and volume) and as a download (the 3MF of the model
/// "Lite bin", as `gridfinity-lite` writes it), each in a fresh generator. `GRIDFINITY_LITE_TALLCUT`
/// (`cutters` or `prism`) replaces each case's `productionTallCut`; `GRIDFINITY_LITE_MODE=build` or `download`
/// times only one; `GRIDFINITY_LITE_EXTRA` adds unvalidated cases. The run ends with the process's
/// peak resident memory, and `GRIDFINITY_LITE_OUTPUT` writes the last 3MF to that path.
struct LiteBuildTimeTests {
    struct Case {
        var label: String
        var configuration: LiteConfiguration
    }

    static func lite(_ gx: Double, _ gy: Double, _ gz: Double, _ nx: Int, _ ny: Int,
                     tab: TabStyle = .auto, holes: LiteHoleStyle = .none, baseDivision: BaseDivision = .auto,
                     bottom: Double = 1, configure: (inout LiteConfiguration) -> Void = { _ in }) -> LiteConfiguration {
        var c = LiteConfiguration()
        c.gridX = gx; c.gridY = gy; c.gridZ = gz; c.compartmentsX = nx; c.compartmentsY = ny
        c.tabStyle = tab; c.holeStyle = holes; c.baseDivisionX = baseDivision; c.baseDivisionY = baseDivision
        c.bottomThickness = bottom
        configure(&c)
        return c
    }

    /// The standard list, validated. The corners use the maxima of `LiteLimits`, so they stay the
    /// corners when a limit changes.
    static var cases: [Case] {
        let n = LiteLimits.compartments.upperBound, g = LiteLimits.gridSize.upperBound
        let division = LiteLimits.baseDivision, d = division.rawValue
        let top = LiteLimits.unitsHeight.upperBound
        let h = g - LiteLimits.gridStep, floor = LiteLimits.bottomThickness.upperBound
        return [
            Case(label: "1x1x2, 1 x 1", configuration: lite(1, 1, 2, 1, 1)),
            Case(label: "3x3x6, 2 x 2 (page and original default)", configuration: LiteInput.defaults.configuration),
            Case(label: "\(g)x\(g)x6, 1 x 1", configuration: lite(g, g, 6, 1, 1)),
            Case(label: "\(g)x\(g)x6, 2 x 2, auto tabs", configuration: lite(g, g, 6, 2, 2)),
            Case(label: "\(g)x\(g)x6, 3 x 3, center tabs", configuration: lite(g, g, 6, 3, 3, tab: .center)),
            Case(label: "\(g)x\(g)x\(top), \(n) x \(n), auto tabs", configuration: lite(g, g, top, n, n)),
            Case(label: "\(g)x\(g)x\(top), \(n) x \(n), no tabs, slit holes, base division \(d)",
                 configuration: lite(g, g, top, n, n, tab: .none, holes: .magnetAndScrewSlit, baseDivision: division)),
            Case(label: "\(g)x\(g)x\(top), \(n) x \(n), magnet holes, base division \(d), bottom 0.4",
                 configuration: lite(g, g, top, n, n, holes: .magnet, baseDivision: division, bottom: 0.4)),
            Case(label: "\(g)x\(g)x\(top), \(n) x \(n), slit holes, only corners",
                 configuration: lite(g, g, top, n, n, holes: .magnetAndScrewSlit) { $0.onlyCorners = true }),
            Case(label: "\(g)x\(g)x2, \(n) x \(n) (no tabs)", configuration: lite(g, g, 2, n, n)),
            Case(label: "\(g)x\(g), internal 76.8 mm snapped, no lip (same height), \(n) x \(n)",
                 configuration: lite(g, g, 76.8, n, n) {
                     $0.heightMode = .internalMillimeters; $0.snapHeight = true; $0.lipStyle = .removedKeepHeight
                 }),
            Case(label: "\(g)x\(g)x\(top), \(n) x \(n), slit holes, bottom \(floor)",
                 configuration: lite(g, g, top, n, n, holes: .magnetAndScrewSlit, bottom: floor)),
            // Half cells have two feet per cell along each axis with Auto, and the feet (built
            // twice) and a thick floor cost the most: these are the slowest corners of the sweeps.
            Case(label: "\(h)x\(h)x\(top), \(n) x \(n), slit holes (half cells: 2 feet per cell)",
                 configuration: lite(h, h, top, n, n, holes: .magnetAndScrewSlit)),
            Case(label: "\(h)x\(h)x\(top), \(n) x \(n), slit holes, bottom \(floor) (half cells)",
                 configuration: lite(h, h, top, n, n, holes: .magnetAndScrewSlit, bottom: floor)),
            Case(label: "\(h)x\(h)x\(top), \(n) x \(n), slit holes, only corners, bottom \(floor) (half cells)",
                 configuration: lite(h, h, top, n, n, holes: .magnetAndScrewSlit, bottom: floor) { $0.onlyCorners = true }),
            Case(label: "\(h)x\(h)x\(top), \(n) x \(n), full tabs, no holes, bottom \(floor) (half cells)",
                 configuration: lite(h, h, top, n, n, tab: .full, bottom: floor)),
            // Compartments under 21.54 mm deep (at most 2 cells deep with 4 rows) take the tall
            // cutters (`productionTallCut` is `.cutters`), which cost more than the prism
            Case(label: "\(h)x2x\(top), \(n) x \(n), slit holes, bottom \(floor) (shallow, 19.5 mm)",
                 configuration: lite(h, 2, top, n, n, holes: .magnetAndScrewSlit, bottom: floor)),
            Case(label: "\(h)x1.5x\(top), \(n) x \(n), slit holes, bottom \(floor) (shallow, 14.25 mm)",
                 configuration: lite(h, 1.5, top, n, n, holes: .magnetAndScrewSlit, bottom: floor)),
            Case(label: "\(h)x1.5x\(top), \(n) x \(n), slit holes, only corners, bottom \(floor) (shallow)",
                 configuration: lite(h, 1.5, top, n, n, holes: .magnetAndScrewSlit, bottom: floor) { $0.onlyCorners = true }),
            Case(label: "\(h)x1.5x\(top), \(n) x \(n), full tabs, slit holes, bottom \(floor) (shallow)",
                 configuration: lite(h, 1.5, top, n, n, tab: .full, holes: .magnetAndScrewSlit, bottom: floor)),
            Case(label: "\(h)x1x\(top), \(n) x \(n), slit holes, bottom \(floor) (shallow, 9 mm)",
                 configuration: lite(h, 1, top, n, n, holes: .magnetAndScrewSlit, bottom: floor)),
            Case(label: "\(g)x2x\(top), \(n) x \(n), slit holes, base division \(d), bottom \(floor) (shallow)",
                 configuration: lite(g, 2, top, n, n, holes: .magnetAndScrewSlit, baseDivision: division, bottom: floor)),
            Case(label: "1x1x12, 4 x 4, auto tabs (shallow, the review's example)", configuration: lite(1, 1, 12, 4, 4)),
        ].map { Case(label: $0.label, configuration: $0.configuration.validated()) }
    }

    /// Extra cases from `GRIDFINITY_LITE_EXTRA`, unvalidated, to probe beyond the limits: semicolon
    /// separated `gx,gy,gz,divx,divy` with optional `tab,hole,basediv,bottom,corners,lip` (raw values;
    /// `corners` 1 sets Only corners, `lip` is the `LipStyle`). `GRIDFINITY_LITE_EXTRA_ONLY=1` skips
    /// the standard list.
    static var extraCases: [Case] {
        guard let s = ProcessInfo.processInfo.environment["GRIDFINITY_LITE_EXTRA"] else { return [] }
        return s.split(separator: ";").compactMap { item in
            let f = item.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard f.count >= 5 else { return nil }
            let field = { (i: Int, d: Int) in f.count > i ? Int(f[i]) : d }
            guard let tab = TabStyle(rawValue: field(5, 1)), let hole = LiteHoleStyle(rawValue: field(6, 0)),
                  let division = BaseDivision(rawValue: field(7, 0)),
                  let lip = LipStyle(rawValue: field(10, 0)) else { return nil }
            return Case(label: "extra \(item)",
                        configuration: lite(f[0], f[1], f[2], Int(f[3]), Int(f[4]), tab: tab, holes: hole,
                                            baseDivision: division, bottom: f.count > 8 ? f[8] : 1) {
                            $0.onlyCorners = field(9, 0) == 1; $0.lipStyle = lip
                        })
        }
    }

    /// The tall cut `GRIDFINITY_LITE_TALLCUT` asks for, or nil for each case's `productionTallCut`.
    static var tallCut: LiteTallCut? {
        switch ProcessInfo.processInfo.environment["GRIDFINITY_LITE_TALLCUT"] {
        case "cutters": .cutters
        case "prism": .prism
        default: nil
        }
    }

    static func seconds(_ d: Duration) -> Double {
        Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18
    }

    func geometry(_ c: Case) -> any Geometry3D {
        let design = LiteDesign(c.configuration)
        return design.geometry(fillets: LiteDesign.productionFillets, tallCut: Self.tallCut ?? design.productionTallCut)
    }

    func build(_ c: Case) async throws -> (wall: Double, cpu: Double, volume: Double) {
        let g = geometry(c)
        var volume = 0.0
        let cpu0 = processCPUSeconds()
        let elapsed = try await ContinuousClock().measure {
            volume = try await ModelFileGenerator.evaluate { evaluator in
                _ = await evaluator.bounds(of: g)
                return await evaluator.measurements(of: g).volume
            }
        }
        return (Self.seconds(elapsed), processCPUSeconds() - cpu0, volume)
    }

    func download(_ c: Case) async throws -> (wall: Double, cpu: Double, bytes: Int) {
        let g = geometry(c)
        let color = LiteInput.defaults.color
        var bytes = 0
        var data = Data()
        let cpu0 = processCPUSeconds()
        let elapsed = try await ContinuousClock().measure {
            let file = try await ModelFileGenerator().build(named: "Lite bin") {
                g.inPart(name: "Lite bin", color: color)
            }
            data = try await file.data()
            bytes = data.count
        }
        let cpu = processCPUSeconds() - cpu0
        // `GRIDFINITY_LITE_OUTPUT` keeps the last 3MF, to count its triangles.
        if let path = ProcessInfo.processInfo.environment["GRIDFINITY_LITE_OUTPUT"] {
            try data.write(to: URL(fileURLWithPath: path))
        }
        return (Self.seconds(elapsed), cpu, bytes)
    }

    static func median(_ values: [Double]) -> Double { values.sorted()[values.count / 2] }

    /// The rule, in release builds only: under 5 s CPU for every validated case.
    static func expectUnderRule(_ cpu: Double, inRange: Bool, _ label: String) {
        #if !DEBUG
        if inRange { #expect(cpu < 5, "\(label): \(cpu) s CPU") }
        #endif
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["GRIDFINITY_BENCH"] == "1"))
    func `native lite build times`() async throws {
        let env = ProcessInfo.processInfo.environment
        let n = Int(env["GRIDFINITY_RUNS"] ?? "3") ?? 3
        let mode = env["GRIDFINITY_LITE_MODE"] ?? ""
        print("BENCH | tall cut \(Self.tallCut.map { "\($0)" } ?? "production")")
        let standard = env["GRIDFINITY_LITE_EXTRA_ONLY"] == "1" ? [] : Self.cases
        for (c, inRange) in standard.map({ ($0, true) }) + Self.extraCases.map({ ($0, false) }) {
            var line = "BENCH | \(c.label) | \(Self.tallCut ?? LiteDesign(c.configuration).productionTallCut)"
            if mode != "download" {
                var walls: [Double] = [], cpus: [Double] = [], volume = 0.0
                for _ in 0..<n {
                    let r = try await build(c)
                    walls.append(r.wall); cpus.append(r.cpu); volume = r.volume
                    if r.wall > 120 { break }
                }
                line += " | build \(String(format: "%.2f", Self.median(walls))) | \(String(format: "%.2f", Self.median(cpus))) | \(String(format: "%.1f", volume))"
                Self.expectUnderRule(Self.median(cpus), inRange: inRange, c.label)
            }
            if mode != "build" {
                var walls: [Double] = [], cpus: [Double] = [], bytes = 0
                for _ in 0..<n {
                    let r = try await download(c)
                    walls.append(r.wall); cpus.append(r.cpu); bytes = r.bytes
                    if r.wall > 120 { break }
                }
                line += " | download \(String(format: "%.2f", Self.median(walls))) | \(String(format: "%.2f", Self.median(cpus))) | \(bytes) bytes"
                Self.expectUnderRule(Self.median(cpus), inRange: inRange, c.label)
            }
            print(line)
        }
        // The process's peak resident memory (bytes on Darwin). Run one case per process
        // (`GRIDFINITY_LITE_EXTRA_ONLY=1`, one `GRIDFINITY_LITE_EXTRA` case) to read it per case.
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        print("BENCH | peak resident memory \(usage.ru_maxrss / 1_000_000) MB")
    }
}
