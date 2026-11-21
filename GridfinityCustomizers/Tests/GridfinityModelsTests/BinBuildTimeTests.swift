import Testing
import Foundation
import Cadova
import GridfinityRebuilt
import GridfinityTestSupport
@testable import GridfinityModels

/// Opt-in native build-time benchmark of the bin. Run from `GridfinityCustomizers/` with
/// `GRIDFINITY_BENCH=1 swift test --skip-update --no-parallel --filter BinBuildTime`, and in a
/// release build with `-c release -Xswiftc -enable-testing` added.
///
/// Each case is timed two ways, each in a fresh generator so no run is served from a cache:
/// - build: `ModelFileGenerator.evaluate` of the geometry, measuring bounds and volume, so the
///   whole tree is evaluated;
/// - download: what the page does for a download, `ModelFileGenerator.build` of the model "Bin"
///   (the geometry in the part "Bin", as `gridfinity-bin` builds it) into a 3MF, then its `data()`.
/// Wall time is `ContinuousClock`; CPU time is the process's user plus system time over the run,
/// the guide to a single-threaded browser build. `GRIDFINITY_BIN_MODE=build` or `download` times
/// only one of the two.
struct BinBuildTimeTests {
    struct Case {
        var label: String
        var configuration: BinConfiguration
    }

    static func compartments(_ gx: Double, _ gy: Double, _ gz: Double, _ dx: Int, _ dy: Int,
                             tab: TabStyle = .auto, holes: BinHoleStyle = .refined,
                             baseDivision: BaseDivision = .auto) -> BinConfiguration {
        var c = BinConfiguration()
        c.gridX = gx; c.gridY = gy; c.gridZ = gz
        c.interior = .compartments; c.compartmentsX = dx; c.compartmentsY = dy
        c.tabStyle = tab; c.holeStyle = holes
        c.baseDivisionX = baseDivision; c.baseDivisionY = baseDivision
        return c
    }

    static func cylinders(_ gx: Double, _ gy: Double, _ gz: Double, _ cx: Int, _ cy: Int,
                          diameter: Double, height: Double, depth: Double, orientation: CylinderOrientation,
                          holes: BinHoleStyle = .magnetAndScrewSlit, baseDivision: BaseDivision = .auto) -> BinConfiguration {
        var c = BinConfiguration()
        c.gridX = gx; c.gridY = gy; c.gridZ = gz
        c.interior = .cylinders; c.cylindersX = cx; c.cylindersY = cy
        c.cylinderDiameter = diameter; c.cylinderHeight = height; c.cylinderDepth = depth
        c.cylinderOrientation = orientation; c.holeStyle = holes
        c.baseDivisionX = baseDivision; c.baseDivisionY = baseDivision
        return c
    }

    /// The standard list, validated. The corners use the maxima of `BinLimits`, so they stay the
    /// corners when a limit changes.
    static var cases: [Case] {
        let n = BinLimits.compartments.upperBound, cyl = BinLimits.cylinders.upperBound
        let division = BinLimits.baseDivision, d = division.rawValue
        let dMax = BinLimits.cylinderDiameter.upperBound, hMax = BinLimits.cylinderHeight.upperBound

        var feet = BinConfiguration()
        feet.gridX = 6; feet.gridY = 6; feet.gridZ = 6
        feet.interior = .solid; feet.holeStyle = .magnetAndScrewSlit
        feet.baseDivisionX = division; feet.baseDivisionY = division

        func cylinderCase(_ label: String, _ c: BinConfiguration) -> Case {
            let v = c.validated()
            return Case(label: "6x6x12, \(v.cylindersX) x \(v.cylindersY) cylinders, \(label)", configuration: v)
        }

        return [
            Case(label: "1x1x2, 1 compartment", configuration: compartments(1, 1, 2, 1, 1)),
            Case(label: "3x2x6, 1 compartment (page default)", configuration: BinInput.defaults.configuration),
            Case(label: "3x2x6 solid, refined holes (original default)", configuration: BinConfiguration()),
            Case(label: "6x6x6, 2 x 2 compartments, auto tabs", configuration: compartments(6, 6, 6, 2, 2)),
            Case(label: "6x6x6, 3 x 3 compartments, center tabs", configuration: compartments(6, 6, 6, 3, 3, tab: .center)),
            Case(label: "6x6x6, 6 x 6 compartments", configuration: compartments(6, 6, 6, 6, 6)),
            Case(label: "6x6x12, \(n) x \(n) compartments, refined holes", configuration: compartments(6, 6, 12, n, n)),
            Case(label: "6x6x12, \(n) x \(n) compartments, no tabs, base division \(d) x \(d), slit holes",
                 configuration: compartments(6, 6, 12, n, n, tab: .none, holes: .magnetAndScrewSlit, baseDivision: division)),
            Case(label: "6x6x12, \(n) x \(n) compartments, base division \(d) x \(d), magnet holes",
                 configuration: compartments(6, 6, 12, n, n, holes: .magnet, baseDivision: division)),
            // The slowest cylinder bins of the sweeps: vertical at the count maximum, and along X or
            // Y at or near the overlap cap (`validated()` lowers the count along the axis)
            cylinderCase("diameter 10, height \(Int(hMax)), recess 30, vertical, base division \(d) x \(d), slit holes",
                         cylinders(6, 6, 12, cyl, cyl, diameter: 10, height: hMax, depth: 30, orientation: .z, baseDivision: division)),
            cylinderCase("diameter 20, height \(Int(hMax)), recess 30, vertical, base division \(d) x \(d), slit holes",
                         cylinders(6, 6, 12, cyl, cyl, diameter: 20, height: hMax, depth: 30, orientation: .z, baseDivision: division)),
            cylinderCase("diameter 15, height \(Int(hMax)), recess 30, along Y, base division \(d) x \(d), slit holes",
                         cylinders(6, 6, 12, 4, cyl, diameter: 15, height: hMax, depth: 30, orientation: .y, baseDivision: division)),
            cylinderCase("diameter 10, height \(Int(hMax)), recess 30, along X, base division \(d) x \(d), slit holes",
                         cylinders(6, 6, 12, cyl, cyl, diameter: 10, height: hMax, depth: 30, orientation: .x, baseDivision: division)),
            cylinderCase("diameter 20, height 20, recess 30, along Y, base division \(d) x \(d), slit holes",
                         cylinders(6, 6, 12, cyl, cyl, diameter: 20, height: 20, depth: 30, orientation: .y, baseDivision: division)),
            // The review's cases
            cylinderCase("diameter 30, height \(Int(hMax)), recess 30, along X, base division \(d) x \(d), slit holes",
                         cylinders(6, 6, 12, cyl, cyl, diameter: 30, height: hMax, depth: 30, orientation: .x, baseDivision: division)),
            cylinderCase("diameter \(Int(dMax)), height \(Int(hMax)), recess \(Int(dMax)), along Y, base division \(d) x \(d), slit holes",
                         cylinders(6, 6, 12, cyl, cyl, diameter: dMax, height: hMax, depth: dMax, orientation: .y, baseDivision: division)),
            cylinderCase("diameter \(Int(dMax)), height \(Int(hMax)), recess 1, along X, auto division, refined holes",
                         cylinders(6, 6, 12, cyl, cyl, diameter: dMax, height: hMax, depth: 1, orientation: .x, holes: .refined)),
            Case(label: "6x6x6 solid, base division \(d) x \(d), slit holes", configuration: feet),
        ].map { Case(label: $0.label, configuration: $0.configuration.validated()) }
    }

    /// Extra cases from `GRIDFINITY_BIN_EXTRA`, unvalidated so they can probe beyond the limits:
    /// semicolon separated `gx,gy,gz,divx,divy` (compartments, auto tabs, refined holes), with
    /// optional further fields `tab,hole,basediv,interior,scoop,orientation`, all but the scoop as raw values (interior 0 compartments,
    /// 1 vertical cylinders of diameter 15 with divx by divy cylinders, 2 solid).
    /// `GRIDFINITY_BIN_EXTRA_ONLY=1` skips the standard list.
    static var extraCases: [Case] {
        guard let s = ProcessInfo.processInfo.environment["GRIDFINITY_BIN_EXTRA"] else { return [] }
        return s.split(separator: ";").compactMap { item in
            let f = item.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard f.count >= 5 else { return nil }
            let field = { (i: Int, d: Int) in f.count > i ? Int(f[i]) : d }
            guard let tab = TabStyle(rawValue: field(5, 1)), let hole = BinHoleStyle(rawValue: field(6, 4)),
                  let division = BaseDivision(rawValue: field(7, 0)) else { return nil }
            var c = compartments(f[0], f[1], f[2], Int(f[3]), Int(f[4]), tab: tab, holes: hole, baseDivision: division)
            switch field(8, 0) {
            case 1:
                c.interior = .cylinders; c.cylindersX = Int(f[3]); c.cylindersY = Int(f[4])
                c.cylinderDiameter = 15; c.cylinderOrientation = .z
            case 2: c.interior = .solid
            default: break
            }
            if f.count > 9 { c.scoop = f[9] }
            if let o = CylinderOrientation(rawValue: field(10, 2)) { c.cylinderOrientation = o }
            return Case(label: "extra \(item)", configuration: c)
        }
    }

    /// Cylinder cases from `GRIDFINITY_BIN_CYL`, unvalidated: semicolon separated
    /// `gx,gy,gz,cdivx,cdivy,diameter,height,depth,orientation,basediv,hole` (orientation, base
    /// division and hole style as raw values; the last three default to 2, 0 and 3).
    static var cylinderCases: [Case] {
        guard let s = ProcessInfo.processInfo.environment["GRIDFINITY_BIN_CYL"] else { return [] }
        return s.split(separator: ";").compactMap { item in
            let f = item.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard f.count >= 8 else { return nil }
            let field = { (i: Int, d: Int) in f.count > i ? Int(f[i]) : d }
            guard let o = CylinderOrientation(rawValue: field(8, 2)), let division = BaseDivision(rawValue: field(9, 0)),
                  let hole = BinHoleStyle(rawValue: field(10, 3)) else { return nil }
            let c = cylinders(f[0], f[1], f[2], Int(f[3]), Int(f[4]), diameter: f[5], height: f[6], depth: f[7],
                              orientation: o, holes: hole, baseDivision: division)
            return Case(label: "cyl \(item)", configuration: c)
        }
    }

    static func seconds(_ d: Duration) -> Double {
        Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18
    }

    /// `GRIDFINITY_BIN_FILLETS` replaces `productionFillets` to compare the decision table's rows:
    /// `offset` (the 3D round offset) or `exact:N` (the exact sum with N sphere segments).
    static var fillets: FilletSettings {
        let s = ProcessInfo.processInfo.environment["GRIDFINITY_BIN_FILLETS"] ?? ""
        if s == "offset" { return FilletSettings(construction: .offset) }
        if s.hasPrefix("exact:"), let n = Int(s.dropFirst(6)) { return FilletSettings(construction: .exact, segments: n) }
        return BinDesign.productionFillets
    }

    /// One build: bounds and volume in a fresh evaluation.
    func build(_ c: Case) async throws -> (wall: Double, cpu: Double, volume: Double) {
        let g = BinDesign(c.configuration).geometry(fillets: Self.fillets)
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

    /// One download: the 3MF of the model "Bin" in a fresh generator, as `gridfinity-bin` writes it.
    func download(_ c: Case) async throws -> (wall: Double, cpu: Double, bytes: Int) {
        let g = BinDesign(c.configuration).geometry(fillets: Self.fillets)
        let color = BinInput.defaults.color
        var bytes = 0
        let cpu0 = processCPUSeconds()
        let elapsed = try await ContinuousClock().measure {
            let file = try await ModelFileGenerator().build(named: "Bin") {
                g.inPart(name: "Bin", color: color)
            }
            bytes = try await file.data().count
        }
        return (Self.seconds(elapsed), processCPUSeconds() - cpu0, bytes)
    }

    static func median(_ values: [Double]) -> Double { values.sorted()[values.count / 2] }

    /// The rule: every validated configuration of the standard list builds and downloads in under
    /// 5 s of CPU time in a release build. Debug builds are only recorded (the Swift fillet code is
    /// 15 to 20 times slower there), and the unvalidated extra cases may go beyond the limits.
    static func expectUnderRule(_ cpu: Double, inRange: Bool, _ label: String) {
        #if !DEBUG
        if inRange { #expect(cpu < 5, "\(label): \(cpu) s CPU") }
        #endif
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["GRIDFINITY_BENCH"] == "1"))
    func `native bin build times`() async throws {
        let env = ProcessInfo.processInfo.environment
        let only = env["GRIDFINITY_BIN_EXTRA_ONLY"] == "1"
        let n = Int(env["GRIDFINITY_RUNS"] ?? "3") ?? 3
        let mode = env["GRIDFINITY_BIN_MODE"] ?? ""
        let standard = (only ? [] : Self.cases).map { ($0, true) }
        for (c, inRange) in standard + (Self.extraCases + Self.cylinderCases).map({ ($0, false) }) {
            var line = "BENCH | \(c.label)"
            if mode != "download" {
                var walls: [Double] = [], cpus: [Double] = []
                var volume = 0.0
                for _ in 0..<n {
                    let r = try await build(c)
                    walls.append(r.wall); cpus.append(r.cpu); volume = r.volume
                    if r.wall > 120 { break }
                }
                let runs = zip(walls, cpus).map { String(format: "%.2f/%.2f", $0, $1) }.joined(separator: " ")
                line += " | build \(String(format: "%.2f", Self.median(walls))) | \(String(format: "%.2f", Self.median(cpus))) | \(runs) | \(String(format: "%.1f", volume))"
                Self.expectUnderRule(Self.median(cpus), inRange: inRange, c.label)
            }
            if mode != "build" {
                var walls: [Double] = [], cpus: [Double] = []
                var bytes = 0
                for _ in 0..<n {
                    let r = try await download(c)
                    walls.append(r.wall); cpus.append(r.cpu); bytes = r.bytes
                    if r.wall > 120 { break }
                }
                let runs = zip(walls, cpus).map { String(format: "%.2f/%.2f", $0, $1) }.joined(separator: " ")
                line += " | download \(String(format: "%.2f", Self.median(walls))) | \(String(format: "%.2f", Self.median(cpus))) | \(runs) | \(bytes) bytes"
                Self.expectUnderRule(Self.median(cpus), inRange: inRange, c.label)
            }
            print(line)
        }
    }
}
