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

    /// The page lists Tab style when `tabsPossible` and Funnels when `funnelsPossible`; an
    /// unlisted control keeps its default, which must then not change the bin.
    @Test func `the tab style and funnel toggle matter exactly when they are possible`() {
        var checked = (tabs: 0, noTabs: 0, funnels: 0, noFunnels: 0)
        for mode in [HeightMode.units, .internalMillimeters, .externalMillimeters] {
            let range = VaseLimits.height(for: mode)
            for gridZ in stride(from: range.lowerBound, through: range.upperBound, by: mode == .units ? 1 : 2) {
                for gridX in [1, 3] {
                    for compartments in 1...3 {
                        for lip in [true, false] {
                            var c = VaseConfiguration()
                            c.heightMode = mode; c.gridZ = gridZ; c.gridX = gridX; c.compartments = compartments; c.lip = lip
                            let possible = VaseGeometry(c.validated()).tabsPossible
                            for style in VaseTabStyle.allCases {
                                var s = c; s.tabStyle = style
                                let g = VaseGeometry(s.validated())
                                #expect(g.tabsPossible == possible, "\(s)")
                                // Without tabs every style builds the same bin; with them only None drops them
                                #expect((g.tabStyle == .none) == (!possible || style == .none), "\(s)")
                                var off = s; off.funnel = false
                                let funnels = VaseGeometry(s.validated()), noFunnels = VaseGeometry(off.validated())
                                #expect(funnels.funnelsPossible == noFunnels.funnelsPossible, "\(s)")
                                #expect(funnels.funnelsActive == funnels.funnelsPossible, "\(s)")
                                #expect(!noFunnels.funnelsActive, "\(s)")
                                if funnels.funnelsPossible { #expect(possible && style != .none, "\(s)") }
                                checked.funnels += funnels.funnelsPossible ? 1 : 0
                                checked.noFunnels += funnels.funnelsPossible ? 0 : 1
                            }
                            if possible { checked.tabs += 1 } else { checked.noTabs += 1 }
                        }
                    }
                }
            }
        }
        // Every branch is reached
        #expect(checked.tabs > 0 && checked.noTabs > 0 && checked.funnels > 0 && checked.noFunnels > 0, "\(checked)")
    }
}
