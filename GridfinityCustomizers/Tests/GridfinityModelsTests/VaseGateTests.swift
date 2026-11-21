import Testing
import Cadova
import GridfinityRebuilt
import GridfinityTestSupport
@testable import GridfinityModels

/// The tab gate of QV1: with `keepTabsAboveBed` the port drops the tabs when the tab wedge's lowest
/// point, height + 2.1 - 2 * tabRise, would be below the bed. The reference is the vase file with
/// the same gate patched into line 87 (generate.py, `vase_patched_scad()`).
struct VaseGateTests {
    let refs = VaseReference.refs

    @Test func `the port drops tabs that would reach below the bed`() async throws {
        let g = VaseGeometry(try VaseReference.configuration("vase_internal12_patched", original: false))
        #expect(g.tabStyle == .none)
        let bin = g.bin(cornerSegments: 16)
        try await expectMatchesReference("vase_internal12_patched", bin, references: refs)
        #expect(try await measure(bin).min.z > -1e-9)
    }

    @Test func `the gate changes no bin of whole units`() {
        for units in 2...12 {
            for style in VaseTabStyle.allCases {
                for compartments in 1...3 {
                    var c = VaseConfiguration()
                    c.gridZ = Double(units); c.tabStyle = style; c.compartments = compartments
                    var original = c
                    original.keepTabsAboveBed = false
                    #expect(VaseGeometry(c).tabStyle == VaseGeometry(original).tabStyle, "\(units) \(style) \(compartments)")
                }
            }
        }
    }

    @Test(arguments: [6.8, 10.0, 12.0, 13.0, 14.0, 20.0])
    func `millimeter-mode bins never reach below the bed`(_ internalHeight: Double) {
        var c = VaseConfiguration()
        c.heightMode = .internalMillimeters
        c.gridZ = internalHeight
        let g = VaseGeometry(c)
        #expect(g.tabStyle == .none || g.height + 2.1 - 2 * g.tabRise >= 0)
    }
}
