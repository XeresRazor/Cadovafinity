import Testing
import Cadova
import GridfinityRebuilt
@testable import GridfinityModels

struct BinInputTests {
    @Test func `the defaults give a 3x2x6 bin with one compartment`() {
        let i = BinInput.defaults
        #expect(i == BinInput())
        let c = i.configuration
        #expect(c.gridX == 3 && c.gridY == 2 && c.gridZ == 6 && c.heightMode == .units)
        #expect(!c.snapHeight && c.lipStyle == .regular && c.lipStyleShapesWall)
        #expect(c.interior == .compartments && c.compartmentsX == 1 && c.compartmentsY == 1)
        #expect(c.tabStyle == .auto && c.scoop == 1)
        #expect(c.holeStyle == .refined && !c.onlyCorners)
        #expect(c.baseDivisionX == .auto && c.baseDivisionY == .auto)
        #expect(c.internalHeight == 0)
        #expect(BinDesign(c).storageHeight == 37)
        #expect(i.color == Color(hex: "#FF6347"))
    }

    @Test func `the three height fields describe the same default bin`() {
        var i = BinInput()
        let units = BinDesign(i.configuration).storageHeight
        i.heightStyle = .internalHeight
        #expect(abs(BinDesign(i.configuration).storageHeight - units) < 1e-9)
        i.heightStyle = .externalHeight
        #expect(abs(BinDesign(i.configuration).storageHeight - units) < 1e-9)
    }

    @Test func `each height style puts its own value into gridZ with its mode`() {
        var i = BinInput()
        i.unitsHeight = 4; i.internalHeight = 20; i.externalHeight = 50
        i.heightStyle = .sevenMillimeterUnits
        #expect(i.configuration.gridZ == 4 && i.configuration.heightMode == .units)
        i.heightStyle = .internalHeight
        #expect(i.configuration.gridZ == 20 && i.configuration.heightMode == .internalMillimeters)
        i.heightStyle = .externalHeight
        #expect(i.configuration.gridZ == 50 && i.configuration.heightMode == .externalMillimeters)
    }

    @Test func `every field reaches the configuration`() {
        var i = BinInput()
        i.gridX = 2.5; i.gridY = 1.5; i.snapHeight = true; i.lipStyle = .removedKeepHeight
        i.interior = .cylinders
        i.compartmentsX = 3; i.compartmentsY = 2; i.tabStyle = .right; i.scoop = 0.25
        i.cylindersX = 4; i.cylindersY = 1; i.cylinderDiameter = 12; i.cylinderHeight = 3
        i.cylinderDepth = 2; i.cylinderOrientation = .y
        i.holeStyle = .magnetAndScrewSlit; i.onlyCorners = true
        i.baseDivisionX = .two; i.baseDivisionY = .one
        let c = i.configuration
        #expect(c.gridX == 2.5 && c.gridY == 1.5 && c.snapHeight && c.lipStyle == .removedKeepHeight)
        #expect(c.interior == .cylinders)
        #expect(c.compartmentsX == 3 && c.compartmentsY == 2 && c.tabStyle == .right && c.scoop == 0.25)
        #expect(c.cylindersX == 4 && c.cylindersY == 1 && c.cylinderDiameter == 12)
        #expect(c.cylinderHeight == 3 && c.cylinderDepth == 2 && c.cylinderOrientation == .y)
        #expect(c.holeStyle == .magnetAndScrewSlit && c.onlyCorners)
        #expect(c.baseDivisionX == .two && c.baseDivisionY == .one)
        // The internal block height reaches a solid bin.
        i.interior = .solid; i.internalBlockHeight = 12
        #expect(i.configuration.internalHeight == 12)
    }

    @Test func `the configuration is validated`() {
        var i = BinInput()
        i.gridX = 0.5; i.compartmentsX = 4; i.scoop = 2; i.unitsHeight = 1
        i.internalBlockHeight = 10; i.holeStyle = .refined; i.onlyCorners = true
        let c = i.configuration
        #expect(c.compartmentsX == 2 && c.scoop == 1 && c.gridZ == 2)
        #expect(c.internalHeight == 0 && !c.onlyCorners)
    }

    @Test func `the page wrappers map to the geometry enums raw value for raw value`() {
        #expect(BinLipStyle.allCases.map(\.rawValue) == [0, 1, 2])
        for s in BinLipStyle.allCases { #expect(s.lipStyle.rawValue == s.rawValue) }
        for (index, s) in BinHeightStyle.allCases.enumerated() { #expect(s.mode.rawValue == index) }
        #expect(BinHeightStyle.allCases.map(\.mode) == [.units, .internalMillimeters, .externalMillimeters])
        #expect(BinLipStyle.allCases.map(\.lipStyle) == [.regular, .removed, .removedKeepHeight])
        for d in BinBaseDivision.allCases { #expect(d.division.rawValue == d.rawValue) }
        #expect(BinBaseDivision.allCases.last?.division == BinLimits.baseDivision)
    }

    @Test func `choices have unique raw values and display names`() {
        func check<T: ParameterChoice & Equatable>(_ type: T.Type, _ names: [String]) {
            #expect(T.allCases.map { $0.parameterString }.count == Set(T.allCases.map { $0.parameterString }).count)
            #expect(T.allCases.map(\.displayName) == names)
            for c in T.allCases { #expect(T(parameterString: c.parameterString) == c) }
        }
        check(BinInterior.self, ["Compartments", "Cylinders", "Solid"])
        check(TabStyle.self, ["Full", "Auto", "Left", "Center", "Right", "None"])
        check(BinHoleStyle.self, ["None", "Magnet", "Magnet and screw", "Magnet and screw (printable slit)",
                                  "Refined (no glue)"])
        check(CylinderOrientation.self, ["Along X", "Along Y", "Vertical"])
        check(BinBaseDivision.self, ["Auto", "1", "2"])
        check(BinHeightStyle.self, ["7 mm units", "Internal height", "Overall height"])
        check(BinLipStyle.self, ["Regular lip", "No lip", "No lip (same height)"])
    }
}
