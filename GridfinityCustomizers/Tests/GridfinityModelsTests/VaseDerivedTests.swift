import Testing
import Foundation
import GridfinityTestSupport
@testable import GridfinityModels

struct VaseDerivedTests {
    /// One entry of Reference/derived.json; the names are the OpenSCAD variables.
    struct Derived: Decodable {
        let defines: [String]
        let d_bottom, x_l, dht, d_height, f2c, me, m, d_ramp, d_edge: Double
        let n_st, n_x, spacing, shift, shiftauto_first, shiftauto_last: Double
    }

    static func recorded() throws -> [String: Derived] {
        let url = VaseReference.refs.packageDirectory.appendingPathComponent("Reference/derived.json")
        return try JSONDecoder().decode([String: Derived].self, from: Data(contentsOf: url))
    }

    @Test func `derived values match OpenSCAD for every recorded case`() throws {
        let all = try Self.recorded()
        #expect(all.count == 15)
        for (name, e) in all.sorted(by: { $0.key < $1.key }) {
            var c = VaseConfiguration()
            c.keepTabsAboveBed = false
            for define in e.defines { try VaseReference.apply(define, to: &c) }
            let g = VaseGeometry(c)
            // OpenSCAD's echo prints 6 significant digits.
            func close(_ a: Double, _ b: Double, _ label: String) {
                #expect(abs(a - b) <= max(1e-5 * abs(b), 1e-6), "\(name) \(label): \(a) vs \(b)")
            }
            close(g.dBottom, e.d_bottom, "d_bottom")
            close(g.xL, e.x_l, "x_l")
            close(g.rawHeight, e.dht, "dht")
            close(g.height, e.d_height, "d_height")
            close(g.f2c, e.f2c, "f2c")
            close(g.me, e.me, "me")
            close(g.m, e.m, "m")
            close(g.dRamp, e.d_ramp, "d_ramp")
            close(g.dEdge, e.d_edge, "d_edge")
            close(g.spacing, e.spacing, "spacing")
            #expect(Double(g.tabStyle.rawValue) == e.n_st, "\(name) n_st")
            #expect(Double(g.tabCopies) == e.n_x, "\(name) n_x")
            #expect(g.shift == e.shift, "\(name) shift")
            #expect(g.shiftAuto(1, g.tabCopies) == e.shiftauto_first, "\(name) shiftauto first")
            #expect(g.shiftAuto(g.tabCopies, g.tabCopies) == e.shiftauto_last, "\(name) shiftauto last")
        }
    }

    @Test func `the inner wall is two lines`() {
        var c = VaseConfiguration()
        c.nozzle = 0.4
        #expect(VaseGeometry(c).innerWall == 0.8)
    }

    @Test func `cutout cells follow xFunc`() {
        var c = VaseConfiguration()
        c.gridX = 5; c.gridY = 3
        func cells(_ style: VaseBaseStyle) -> Int {
            c.baseStyle = style
            let g = VaseGeometry(c)
            return (1...5).flatMap { i in (1...3).map { j in (i, j) } }.filter { g.hasCutout($0.0, $0.1) }.count
        }
        #expect(cells(.all) == 15 && cells(.corners) == 4 && cells(.edges) == 12)
        #expect(cells(.auto) == 6 && cells(.none) == 0)
    }
}
