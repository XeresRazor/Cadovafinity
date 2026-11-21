import Testing
import Foundation
import Cadova
import GridfinityRebuilt
import GridfinityTestSupport
@testable import GridfinityModels

/// Opt-in native build-time benchmark of the bin. Run from `GridfinityCustomizers/` with
/// `GRIDFINITY_BENCH=1 swift test --skip-update --no-parallel --filter BinBuildTime`, and in a
/// release build with `-c release -Xswiftc -enable-testing` added.
/// Each run is a fresh `ModelFileGenerator.evaluate` of `productionGeometry()` that measures bounds
/// and volume, so the whole tree is evaluated. Wall time is `ContinuousClock`; CPU time is the
/// process's user plus system time over the run, the guide to a single-threaded browser build.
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

    /// The standard list, validated. The corners use the maxima of `BinLimits`, so they stay the
    /// corners when a limit changes.
    static var cases: [Case] {
        let n = BinLimits.compartments.upperBound, cyl = BinLimits.cylinders.upperBound
        let division = BinLimits.baseDivision, d = division.rawValue

        var cylinders = BinConfiguration()
        cylinders.gridX = 6; cylinders.gridY = 6; cylinders.gridZ = 6
        cylinders.interior = .cylinders; cylinders.cylindersX = cyl; cylinders.cylindersY = cyl
        cylinders.cylinderDiameter = 15; cylinders.cylinderOrientation = .z
        cylinders.baseDivisionX = division; cylinders.baseDivisionY = division

        var feet = BinConfiguration()
        feet.gridX = 6; feet.gridY = 6; feet.gridZ = 6
        feet.interior = .solid; feet.holeStyle = .magnetAndScrewSlit
        feet.baseDivisionX = division; feet.baseDivisionY = division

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
            Case(label: "6x6x6, \(cyl) x \(cyl) vertical cylinders, diameter 15, base division \(d) x \(d)",
                 configuration: cylinders),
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

    func run(_ c: Case) async throws -> (wall: Double, cpu: Double, volume: Double) {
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

    @Test(.enabled(if: ProcessInfo.processInfo.environment["GRIDFINITY_BENCH"] == "1"))
    func `native bin build times`() async throws {
        let only = ProcessInfo.processInfo.environment["GRIDFINITY_BIN_EXTRA_ONLY"] == "1"
        let n = Int(ProcessInfo.processInfo.environment["GRIDFINITY_RUNS"] ?? "3") ?? 3
        for c in (only ? [] : Self.cases) + Self.extraCases {
            var walls: [Double] = [], cpus: [Double] = []
            var volume = 0.0
            for _ in 0..<n {
                let r = try await run(c)
                walls.append(r.wall); cpus.append(r.cpu); volume = r.volume
                if r.wall > 120 { break }
            }
            let wall = walls.sorted()[walls.count / 2], cpu = cpus.sorted()[cpus.count / 2]
            let runs = zip(walls, cpus).map { String(format: "%.2f/%.2f", $0, $1) }.joined(separator: " ")
            print("BENCH | \(c.label) | \(String(format: "%.2f", wall)) | \(String(format: "%.2f", cpu)) | \(runs) | \(String(format: "%.1f", volume))")
        }
    }
}
