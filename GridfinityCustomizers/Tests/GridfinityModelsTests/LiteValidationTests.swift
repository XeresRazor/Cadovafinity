import Testing
import GridfinityRebuilt
@testable import GridfinityModels

/// Equal in every field.
private func same(_ a: LiteConfiguration, _ b: LiteConfiguration) -> Bool {
    a.gridX == b.gridX && a.gridY == b.gridY && a.gridZ == b.gridZ && a.heightMode == b.heightMode
        && a.snapHeight == b.snapHeight && a.lipStyle == b.lipStyle
        && a.compartmentsX == b.compartmentsX && a.compartmentsY == b.compartmentsY
        && a.tabStyle == b.tabStyle && a.holeStyle == b.holeStyle && a.onlyCorners == b.onlyCorners
        && a.baseDivisionX == b.baseDivisionX && a.baseDivisionY == b.baseDivisionY
        && a.bottomThickness == b.bottomThickness && a.lipStyleShapesWall == b.lipStyleShapesWall
}

/// Every value is a literal, not a `LiteLimits` constant, so a changed limit fails a test.
struct LiteValidationTests {
    static func largest() -> LiteConfiguration {
        var c = LiteConfiguration()
        c.gridX = 4; c.gridY = 4; c.gridZ = 12
        c.compartmentsX = 4; c.compartmentsY = 4; c.tabStyle = .left
        c.holeStyle = .magnetAndScrewSlit; c.onlyCorners = true
        c.baseDivisionX = .one; c.baseDivisionY = .one; c.bottomThickness = 0.4; c.snapHeight = true
        return c
    }

    static func millimeterBin() -> LiteConfiguration {
        var c = LiteConfiguration()
        c.gridX = 2.5; c.gridY = 1.5; c.gridZ = 40; c.heightMode = .internalMillimeters
        c.compartmentsX = 4; c.compartmentsY = 3; c.tabStyle = .full
        c.holeStyle = .magnet; c.lipStyle = .removedKeepHeight; c.bottomThickness = 5
        return c
    }

    /// The lowest corner of every range: half a cell, 2 per half cell, the shortest bin.
    static func smallest() -> LiteConfiguration {
        var c = LiteConfiguration()
        c.gridX = 0.5; c.gridY = 0.5; c.gridZ = 2
        c.compartmentsX = 2; c.compartmentsY = 2; c.tabStyle = .none
        c.holeStyle = .magnetAndScrew; c.baseDivisionX = .one; c.baseDivisionY = .one
        c.bottomThickness = 0.4
        return c
    }

    /// The lowest whole-millimeter overall height with the lip removed (the minimum is 14 + h_lip, Q2).
    static func overallNoLip() -> LiteConfiguration {
        var c = LiteConfiguration()
        c.gridZ = 18; c.heightMode = .externalMillimeters; c.lipStyle = .removed
        return c
    }

    static let inRange: [LiteConfiguration] = [
        LiteConfiguration(), largest(), millimeterBin(), smallest(), overallNoLip(), .openSCADOriginal,
    ]

    @Test(arguments: inRange)
    func `in-range configurations are unchanged`(_ c: LiteConfiguration) {
        #expect(same(c.validated(), c))
    }

    @Test(arguments: inRange + [{
        var c = LiteConfiguration()
        c.gridX = 0.2; c.gridY = 99; c.gridZ = -3; c.compartmentsX = 40; c.compartmentsY = 0
        c.bottomThickness = -1; c.onlyCorners = true; c.baseDivisionX = .four; c.baseDivisionY = .three
        return c
    }(), {
        var c = LiteConfiguration()
        c.gridX = 1.26; c.gridY = 0.74; c.gridZ = 500; c.heightMode = .externalMillimeters
        c.lipStyle = .removed; c.compartmentsX = 7; c.compartmentsY = 3; c.bottomThickness = 9
        return c
    }()])
    func `validation is idempotent`(_ c: LiteConfiguration) {
        let v = c.validated()
        #expect(same(v.validated(), v))
    }

    @Test func `grid sizes are clamped and rounded to half cells`() {
        for (input, expected) in [(-2.0, 0.5), (0.2, 0.5), (1.3, 1.5), (1.2, 1.0), (3.5, 3.5), (4.0, 4.0), (4.2, 4.0), (4.5, 4.0), (6.0, 4.0)] {
            var c = LiteConfiguration(); c.gridX = input
            #expect(c.validated().gridX == expected, "x \(input)")
            c = LiteConfiguration(); c.gridY = input
            #expect(c.validated().gridY == expected, "y \(input)")
        }
    }

    @Test func `every height style and lip style keeps a 9 mm storage height`() {
        for mode in [HeightMode.units, .internalMillimeters, .externalMillimeters] {
            for lip in [LipStyle.regular, .removed, .removedKeepHeight] {
                var c = LiteConfiguration(); c.heightMode = mode; c.lipStyle = lip; c.gridZ = -100
                #expect(LiteDesign(c.validated()).storageHeight >= 9 - 1e-9, "\(mode) \(lip)")
            }
        }
        var c = LiteConfiguration(); c.heightMode = .externalMillimeters; c.lipStyle = .removed; c.gridZ = 14
        #expect(abs(c.validated().gridZ - 17.548) < 1e-9)
        #expect(abs(LiteDesign(c.validated()).storageHeight - 9) < 1e-9)
        c.lipStyle = .regular
        #expect(c.validated().gridZ == 14)
        #expect(abs(LiteDesign(c.validated()).storageHeight - 9) < 1e-9)
    }

    @Test func `each height mode is clamped to its own range`() {
        let cases: [(HeightMode, LipStyle, Double, Double)] = [
            (.units, .regular, 1, 2), (.units, .regular, 13, 12), (.units, .removed, 13, 12),
            (.internalMillimeters, .regular, 0, 6.8), (.internalMillimeters, .regular, 80, 76.8),
            (.externalMillimeters, .regular, 0, 14), (.externalMillimeters, .regular, 90, 84),
            (.externalMillimeters, .removedKeepHeight, 0, 14),
            (.externalMillimeters, .removed, 90, 84),
        ]
        for (mode, lip, input, expected) in cases {
            var c = LiteConfiguration(); c.heightMode = mode; c.lipStyle = lip; c.gridZ = input
            #expect(abs(c.validated().gridZ - expected) < 1e-9, "\(mode) \(lip) \(input)")
        }
        // The Q2 raise is the overall mode's alone: units and internal heights keep their minimum.
        for mode in [HeightMode.units, .internalMillimeters] {
            var c = LiteConfiguration(); c.heightMode = mode; c.lipStyle = .removed; c.gridZ = -1
            #expect(c.validated().gridZ == (mode == .units ? 2 : 6.8), "\(mode)")
        }
    }

    @Test func `compartments are between one and four, at most four per cell`() {
        var c = LiteConfiguration()
        c.compartmentsX = 0; c.compartmentsY = 13
        #expect(c.validated().compartmentsX == 1 && c.validated().compartmentsY == 4)
        c.compartmentsX = -5; c.compartmentsY = 0
        #expect(c.validated().compartmentsX == 1 && c.validated().compartmentsY == 1)
        c.gridX = 0.5; c.compartmentsX = 4
        #expect(c.validated().compartmentsX == 2)
        c.compartmentsX = 3
        #expect(c.validated().compartmentsX == 2)
        c.gridX = 1; c.compartmentsX = 5
        #expect(c.validated().compartmentsX == 4)
        c.gridX = 1.5; c.compartmentsX = 5
        #expect(c.validated().compartmentsX == 4)
        c.gridX = 4; c.compartmentsX = 4
        #expect(c.validated().compartmentsX == 4)
        c.compartmentsX = 5
        #expect(c.validated().compartmentsX == 4)
        c.compartmentsX = 3
        #expect(c.validated().compartmentsX == 3)
        // The Y axis follows its own cell count.
        c = LiteConfiguration(); c.gridX = 4; c.gridY = 0.5; c.compartmentsX = 4; c.compartmentsY = 3
        #expect(c.validated().compartmentsX == 4 && c.validated().compartmentsY == 2)
        c.gridY = 1; c.compartmentsY = 5
        #expect(c.validated().compartmentsY == 4)
    }

    @Test func `tabs do not cap compartments along Y`() {
        // Q35: without a scoop four per cell stay open under every tab, half a cell deep too
        for tab in TabStyle.allCases {
            var c = LiteConfiguration(); c.gridX = 1; c.gridY = 1; c.compartmentsX = 4; c.compartmentsY = 4; c.tabStyle = tab
            #expect(c.validated().compartmentsY == 4 && c.validated().tabStyle == tab, "\(tab)")
            c.gridY = 0.5; c.compartmentsY = 1
            #expect(c.validated().compartmentsY == 1 && c.validated().tabStyle == tab, "\(tab) half")
            c.compartmentsY = 2
            #expect(c.validated().compartmentsY == 2 && c.validated().tabStyle == tab, "\(tab) half, 2")
        }
    }

    @Test func `the bottom thickness stays between 0.4 and 5 mm`() {
        for (input, expected) in [(-1.0, 0.4), (0.2, 0.4), (0.4, 0.4), (2.5, 2.5), (5.0, 5.0), (5.25, 5.0), (7.0, 5.0)] {
            var c = LiteConfiguration(); c.bottomThickness = input
            #expect(c.validated().bottomThickness == expected, "\(input)")
        }
    }

    @Test func `only corners needs a hole style`() {
        for style in LiteHoleStyle.allCases {
            var c = LiteConfiguration(); c.holeStyle = style; c.onlyCorners = true
            #expect(c.validated().onlyCorners == (style != .none), "\(style)")
            c.onlyCorners = false
            #expect(!c.validated().onlyCorners, "\(style) off")
        }
    }

    @Test func `base division above one becomes one`() {
        var c = LiteConfiguration(); c.baseDivisionX = .four; c.baseDivisionY = .three
        #expect(c.validated().baseDivisionX == .one && c.validated().baseDivisionY == .one)
        c.baseDivisionX = .two; c.baseDivisionY = .four
        #expect(c.validated().baseDivisionX == .one && c.validated().baseDivisionY == .one)
        c.baseDivisionX = .auto; c.baseDivisionY = .two
        #expect(c.validated().baseDivisionX == .auto && c.validated().baseDivisionY == .one)
        for d in [BaseDivision.auto, .one] {
            c.baseDivisionX = d; c.baseDivisionY = d
            #expect(c.validated().baseDivisionX == d && c.validated().baseDivisionY == d, "\(d)")
        }
    }

    @Test func `the page steps through the bottom thickness in tenths of a millimeter`() {
        // validated() does not round the floor; the page's control does, so its step is checked here.
        #expect(LiteLimits.bottomThicknessStep == 0.1)
        var c = LiteConfiguration(); c.bottomThickness = 1.23
        #expect(c.validated().bottomThickness == 1.23)
    }

    @Test func `validation keeps the port's lip`() {
        #expect(LiteConfiguration().validated().lipStyleShapesWall)
        #expect(!LiteConfiguration.openSCADOriginal.validated().lipStyleShapesWall)
    }
}
