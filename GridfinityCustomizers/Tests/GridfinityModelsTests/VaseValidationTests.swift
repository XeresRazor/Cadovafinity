import Testing
import GridfinityRebuilt
@testable import GridfinityModels

struct VaseValidationTests {
    @Test func `the defaults are in range`() {
        #expect(VaseConfiguration().validated() == VaseConfiguration())
    }

    @Test func `in-range configuration is unchanged`() {
        var c = VaseConfiguration()
        c.nozzle = 0.8; c.layer = 0.3; c.bottomLayers = 5
        c.gridX = 4; c.gridY = 3; c.gridZ = 9; c.compartments = 7
        c.tabStyle = .broken; c.baseStyle = .corners; c.tabAngle = 45
        c.magnetHoles = false; c.lip = false; c.snapHeight = true; c.keepTabsAboveBed = false
        #expect(c.validated() == c)
        // The ends of every range are in range.
        var low = VaseConfiguration()
        low.nozzle = 0.25; low.layer = 0.1; low.bottomLayers = 0; low.gridX = 1; low.gridY = 1
        low.gridZ = 2; low.compartments = 1; low.tabAngle = 30
        #expect(low.validated() == low)
        var high = VaseConfiguration()
        high.nozzle = 1.0; high.layer = 0.6; high.bottomLayers = 10; high.gridX = 6; high.gridY = 6
        high.gridZ = 12; high.compartments = 12; high.tabAngle = 50
        #expect(high.validated() == high)
    }

    @Test func `the limits`() {
        #expect(VaseLimits.nozzle == 0.25...1.0)
        #expect(VaseLimits.layer == 0.1...0.6)
        #expect(VaseLimits.bottomLayers == 0...10)
        #expect(VaseLimits.gridSize == 1...6)
        #expect(VaseLimits.unitsHeight == 2.0...12.0)
        #expect(VaseLimits.compartments == 1...12)
        #expect(VaseLimits.compartmentsPerCell == 3)
        #expect(VaseLimits.tabAngle == 30.0...50.0)
        #expect(VaseLimits.maxSlabs == 3500)
    }

    @Test func `the millimeter height ranges describe the same bins as the units range`() {
        // Each end of a millimeter range gives the bin height of the matching end in units.
        for (mode, range) in [(HeightMode.internalMillimeters, VaseLimits.internalHeight),
                              (.externalMillimeters, VaseLimits.externalHeight)] {
            for (units, mm) in [(VaseLimits.unitsHeight.lowerBound, range.lowerBound),
                                (VaseLimits.unitsHeight.upperBound, range.upperBound)] {
                var u = VaseConfiguration(); u.gridZ = units
                var m = VaseConfiguration(); m.heightMode = mode; m.gridZ = mm
                let a = VaseGeometry(u).height, b = VaseGeometry(m).height
                #expect(abs(a - b) <= 1e-9, "\(mode) \(mm): \(b) vs \(a)")
            }
        }
        #expect(abs(VaseLimits.internalHeight.lowerBound - 6.8) <= 1e-9)
        #expect(abs(VaseLimits.internalHeight.upperBound - 76.8) <= 1e-9)
        #expect(abs(VaseLimits.externalHeight.lowerBound - 17.8) <= 1e-9)
        #expect(abs(VaseLimits.externalHeight.upperBound - 87.8) <= 1e-9)
    }

    @Test func `nozzle and layer are clamped`() {
        var c = VaseConfiguration()
        c.nozzle = 0.1; c.layer = 0.01
        var v = c.validated()
        #expect(v.nozzle == 0.25 && v.layer == 0.1)
        c.nozzle = 2; c.layer = 0.9
        v = c.validated()
        #expect(v.nozzle == 1.0 && v.layer == 0.6)
    }

    @Test func `the layer is at most the line width`() {
        var c = VaseConfiguration()
        c.nozzle = 0.3; c.layer = 0.5
        #expect(c.validated().layer == 0.3)
        // The line width is clamped first: a 0.1 nozzle becomes 0.25 and limits the layer to it.
        c.nozzle = 0.1; c.layer = 0.4
        let v = c.validated()
        #expect(v.nozzle == 0.25 && v.layer == 0.25)
        // A layer equal to the line width is kept.
        c.nozzle = 0.4; c.layer = 0.4
        #expect(c.validated().layer == 0.4)
    }

    @Test func `bottom layers are clamped`() {
        var c = VaseConfiguration()
        c.bottomLayers = -1
        #expect(c.validated().bottomLayers == 0)
        c.bottomLayers = 20
        #expect(c.validated().bottomLayers == 10)
    }

    @Test func `grid sizes are clamped`() {
        var c = VaseConfiguration()
        c.gridX = 0; c.gridY = 9
        var v = c.validated()
        #expect(v.gridX == 1 && v.gridY == 6)
        c.gridX = 7; c.gridY = -2
        v = c.validated()
        #expect(v.gridX == 6 && v.gridY == 1)
    }

    @Test(arguments: [
        (HeightMode.units, 1.0, 2.0), (.units, 20.0, 12.0),
        (.internalMillimeters, 2.0, 6.8), (.internalMillimeters, 100.0, 76.8),
        (.externalMillimeters, 10.0, 17.8), (.externalMillimeters, 100.0, 87.8),
    ])
    func `the height is clamped to the range of its mode`(mode: HeightMode, gridZ: Double, expected: Double) {
        var c = VaseConfiguration()
        c.heightMode = mode; c.gridZ = gridZ
        let v = c.validated()
        #expect(abs(v.gridZ - expected) <= 1e-9, "\(mode) \(gridZ): \(v.gridZ)")
        // A value inside the millimeter ranges but outside the units range is kept in its mode.
        c.gridZ = 40
        #expect(c.validated().gridZ == (mode == .units ? 12 : 40))
    }

    @Test func `compartments are clamped`() {
        var c = VaseConfiguration()
        c.compartments = 0
        #expect(c.validated().compartments == 1)
        c.compartments = -4
        #expect(c.validated().compartments == 1)
        // At most three per cell.
        c.gridX = 1; c.compartments = 5
        #expect(c.validated().compartments == 3)
        c.gridX = 2; c.compartments = 7
        #expect(c.validated().compartments == 6)
        c.gridX = 3; c.compartments = 9
        #expect(c.validated().compartments == 9)
        // And at most 12 in all.
        c.gridX = 6; c.compartments = 18
        #expect(c.validated().compartments == 12)
        // The per-cell limit uses the clamped grid size.
        c.gridX = 0; c.compartments = 5
        #expect(c.validated().compartments == 3)
    }

    @Test func `tall bins with thin layers get fewer compartments`() {
        func validated(units: Double, layer: Double, compartments: Int) -> VaseConfiguration {
            var c = VaseConfiguration()
            c.gridX = 6; c.gridY = 6; c.gridZ = units; c.nozzle = 0.25; c.layer = layer
            c.compartments = compartments
            return c.validated()
        }
        func slabs(_ c: VaseConfiguration) -> Int { VaseGeometry(c).slabIndices.count * (c.compartments - 1) }
        // 12 units at layer 0.1: 786 slabs per divider, so four dividers (3144 slabs) and five
        // compartments; six would be 3930.
        let tall = validated(units: 12, layer: 0.1, compartments: 12)
        #expect(tall.compartments == 5)
        #expect(slabs(tall) == 3144)
        // 7.5 units at layer 0.115: 409 per divider, eight dividers (3272 slabs).
        #expect(validated(units: 7.5, layer: 0.115, compartments: 12).compartments == 9)
        // 9 units at layer 0.115: 500 per divider, exactly the cap with seven dividers.
        let full = validated(units: 9, layer: 0.115, compartments: 12)
        #expect(full.compartments == 8)
        #expect(slabs(full) == 3500)
        // 6 units at layer 0.115: 318 per divider, all eleven dividers fit (3498 slabs).
        let just = validated(units: 6, layer: 0.115, compartments: 12)
        #expect(just.compartments == 12)
        #expect(slabs(just) == 3498)
        // The cap only lowers: fewer compartments than it allows are kept, and so are the
        // thicker layers of the default nozzle.
        #expect(validated(units: 12, layer: 0.1, compartments: 4).compartments == 4)
        #expect(validated(units: 12, layer: 0.35, compartments: 12).compartments == 12)
        // Every validated bin keeps within the cap, with the largest count it allows.
        for units in stride(from: 2.0, through: 12.0, by: 0.5) {
            for layer in stride(from: 0.1, through: 0.25, by: 0.005) {
                let c = validated(units: units, layer: layer, compartments: 12)
                #expect(slabs(c) <= VaseLimits.maxSlabs, "\(units) units, layer \(layer)")
                if c.compartments < 12 {
                    var more = c; more.compartments += 1
                    #expect(slabs(more) > VaseLimits.maxSlabs, "\(units) units, layer \(layer)")
                }
            }
        }
    }

    @Test func `the tab angle is clamped`() {
        var c = VaseConfiguration()
        c.tabAngle = 10
        #expect(c.validated().tabAngle == 30)
        c.tabAngle = 80
        #expect(c.validated().tabAngle == 50)
    }

    @Test func `values validation does not clamp are kept`() {
        var c = VaseConfiguration()
        c.lipHeightAllowance = 2.5; c.keepTabsAboveBed = false; c.funnel = false
        c.scoop = false; c.inset = false; c.pinch = false; c.baseStyle = .none; c.tabStyle = .none
        #expect(c.validated() == c)
    }

    /// Out-of-range and in-range values for the idempotence and soundness sweeps.
    static func sweep() -> [VaseConfiguration] {
        var all: [VaseConfiguration] = []
        for nozzle in [-1.0, 0.1, 0.25, 0.6, 1.0, 1.5] {
            for layer in [0.0, 0.1, 0.35, 0.6, 2.0] {
                for gridX in [-1, 0, 1, 3, 6, 9] {
                    for compartments in [-1, 0, 1, 4, 13, 40] {
                        for mode in [HeightMode.units, .internalMillimeters, .externalMillimeters] {
                            for gridZ in [-5.0, 0.0, 3.0, 50.0, 200.0] {
                                var c = VaseConfiguration()
                                c.nozzle = nozzle; c.layer = layer; c.gridX = gridX; c.gridY = 1 - gridX
                                c.compartments = compartments; c.heightMode = mode; c.gridZ = gridZ
                                c.bottomLayers = compartments; c.tabAngle = Double(compartments) * 5
                                all.append(c)
                            }
                        }
                    }
                }
            }
        }
        return all
    }

    @Test func `validation is idempotent`() {
        for c in Self.sweep() {
            let v = c.validated()
            #expect(v.validated() == v, "\(c)")
        }
    }

    /// The conditions the vase geometry needs to be a valid solid with every feature in place.
    func expectSound(_ v: VaseConfiguration, _ label: String) {
        let g = VaseGeometry(v), d = g.d
        if g.tabStyle != .none {
            #expect(g.tabLength - 4 * v.nozzle > 0, "tab cutter length \(g.tabLength - 4 * v.nozzle): \(label)")
        }
        #expect(g.innerWall < d.dWall2 - d.dClear, "inner wall: \(label)")
        #expect(d.dWall2 - 2 * v.nozzle - 2 * d.dClear > 0, "pinch corner cut: \(label)")
        #expect(g.height - 1.2 - d.dWall2 + g.innerWall > 0, "inner wall height: \(label)")
        #expect(g.height > g.dBottom + v.layer, "floor: \(label)")
    }

    @Test func `every validated configuration is geometrically sound`() {
        var count = 0
        for gridX in 1...6 {
            for compartments in 1...18 {
                // In range and past both ends; validation clamps the outer values.
                for nozzle in [0.1, 0.25, 1.0, 1.5] {
                    for tabStyle in VaseTabStyle.allCases {
                        for mode in [HeightMode.units, .internalMillimeters, .externalMillimeters] {
                            let range = VaseLimits.height(for: mode)
                            for gridZ in [range.lowerBound, range.upperBound, range.lowerBound - 10] {
                                for lip in [true, false] {
                                    var c = VaseConfiguration()
                                    c.gridX = gridX; c.compartments = compartments; c.nozzle = nozzle
                                    c.layer = 0.6; c.bottomLayers = 10
                                    c.tabStyle = tabStyle; c.heightMode = mode; c.gridZ = gridZ; c.lip = lip
                                    let v = c.validated()
                                    expectSound(v, "\(v)")
                                    count += 1
                                }
                            }
                        }
                    }
                }
            }
        }
        #expect(count == 6 * 18 * 4 * 7 * 3 * 3 * 2)
    }

    @Test func `the sweep's validated configurations are geometrically sound`() {
        for c in Self.sweep() { expectSound(c.validated(), "\(c)") }
    }
}
