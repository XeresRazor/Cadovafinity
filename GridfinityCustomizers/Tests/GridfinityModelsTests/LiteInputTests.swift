import Testing
import Cadova
import GridfinityRebuilt
@testable import GridfinityModels

struct LiteInputTests {
    @Test func `the defaults are gridfinity-rebuilt-lite.scad's`() {
        let i = LiteInput.defaults
        #expect(i == LiteInput())
        let c = i.configuration
        let file = LiteConfiguration()
        #expect(c.gridX == file.gridX && c.gridY == file.gridY && c.gridZ == file.gridZ)
        #expect(c.heightMode == file.heightMode && c.snapHeight == file.snapHeight)
        #expect(c.lipStyle == file.lipStyle && c.lipStyleShapesWall == file.lipStyleShapesWall)
        #expect(c.compartmentsX == file.compartmentsX && c.compartmentsY == file.compartmentsY)
        #expect(c.tabStyle == file.tabStyle && c.holeStyle == file.holeStyle && c.onlyCorners == file.onlyCorners)
        #expect(c.baseDivisionX == file.baseDivisionX && c.baseDivisionY == file.baseDivisionY)
        #expect(c.bottomThickness == file.bottomThickness)
        // The file's values, written out.
        #expect(c.gridX == 3 && c.gridY == 3 && c.gridZ == 6 && c.heightMode == .units)
        #expect(!c.snapHeight && c.lipStyle == .regular && c.lipStyleShapesWall)
        #expect(c.compartmentsX == 2 && c.compartmentsY == 2 && c.tabStyle == .auto)
        #expect(c.holeStyle == .none && !c.onlyCorners && c.baseDivisionX == .auto && c.baseDivisionY == .auto)
        #expect(c.bottomThickness == 1)
        #expect(LiteDesign(c).storageHeight == 37)
        #expect(i.color == Color(hex: "#FF6347"))
    }

    @Test func `the three height fields describe the same default bin`() {
        var i = LiteInput()
        #expect(LiteDesign(i.configuration).storageHeight == 37)
        i.heightStyle = .internalHeight
        #expect(abs(LiteDesign(i.configuration).storageHeight - 37) < 1e-9)
        i.heightStyle = .externalHeight
        #expect(abs(LiteDesign(i.configuration).storageHeight - 37) < 1e-9)
    }

    @Test func `each height style puts its own value into gridZ with its mode`() {
        var i = LiteInput()
        i.unitsHeight = 4; i.internalHeight = 20; i.externalHeight = 50
        i.heightStyle = .sevenMillimeterUnits
        #expect(i.configuration.gridZ == 4 && i.configuration.heightMode == .units)
        i.heightStyle = .internalHeight
        #expect(i.configuration.gridZ == 20 && i.configuration.heightMode == .internalMillimeters)
        i.heightStyle = .externalHeight
        #expect(i.configuration.gridZ == 50 && i.configuration.heightMode == .externalMillimeters)
    }

    @Test func `every field reaches the configuration`() {
        var i = LiteInput()
        i.gridX = 2.5; i.gridY = 1.5; i.unitsHeight = 9; i.snapHeight = true; i.lipStyle = .removedKeepHeight
        i.compartmentsX = 4; i.compartmentsY = 3; i.tabStyle = .right
        i.holeStyle = .magnetAndScrewSlit; i.onlyCorners = true
        i.baseDivisionX = .one; i.baseDivisionY = .auto; i.bottomThickness = 2.3
        let c = i.configuration
        #expect(c.gridX == 2.5 && c.gridY == 1.5 && c.gridZ == 9 && c.heightMode == .units)
        #expect(c.snapHeight && c.lipStyle == .removedKeepHeight && c.lipStyleShapesWall)
        #expect(c.compartmentsX == 4 && c.compartmentsY == 3 && c.tabStyle == .right)
        #expect(c.holeStyle == .magnetAndScrewSlit && c.onlyCorners)
        #expect(c.baseDivisionX == .one && c.baseDivisionY == .auto)
        i.baseDivisionX = .auto; i.baseDivisionY = .one
        #expect(i.configuration.baseDivisionX == .auto && i.configuration.baseDivisionY == .one)
        #expect(c.bottomThickness == 2.3)
        i.lipStyle = .removed
        #expect(i.configuration.lipStyle == .removed)
    }

    @Test func `the configuration is validated`() {
        var i = LiteInput()
        i.gridX = 0.5; i.compartmentsX = 4; i.unitsHeight = 1; i.bottomThickness = 0
        i.holeStyle = .none; i.onlyCorners = true
        let c = i.configuration
        #expect(c.compartmentsX == 2 && c.gridZ == 2 && c.bottomThickness == 0.4 && !c.onlyCorners)
    }

    @Test func `hole styles map to the file's style_hole and to the standard bin's`() {
        #expect(LiteHoleStyle.allCases.map(\.rawValue) == [0, 1, 2, 3])
        let standard: [LiteHoleStyle: BinHoleStyle] = [
            .none: .none, .magnet: .magnet, .magnetAndScrew: .magnetAndScrew, .magnetAndScrewSlit: .magnetAndScrewSlit,
        ]
        for s in LiteHoleStyle.allCases {
            #expect(standard[s]?.rawValue == s.rawValue, "\(s)")
            #expect(s.displayName == standard[s]?.displayName, "\(s)")
        }
    }

    @Test func `base division choices are Auto and 1, the same raw values as BaseDivision`() {
        #expect(LiteBaseDivision.allCases.map(\.rawValue) == [0, 1])
        for d in LiteBaseDivision.allCases { #expect(d.division.rawValue == d.rawValue, "\(d)") }
        #expect(LiteBaseDivision.allCases.last?.division == LiteLimits.baseDivision)
        #expect(LiteBaseDivision.allCases.map(\.displayName) == ["Auto", "1"])
        let strings = LiteBaseDivision.allCases.map(\.parameterString)
        #expect(strings.count == Set(strings).count)
        for d in LiteBaseDivision.allCases { #expect(LiteBaseDivision(parameterString: d.parameterString) == d) }
    }

    @Test func `hole style choices have unique raw values and display names`() {
        let names = LiteHoleStyle.allCases.map(\.displayName)
        #expect(names == ["None", "Magnet", "Magnet and screw", "Magnet and screw (printable slit)"])
        let strings = LiteHoleStyle.allCases.map(\.parameterString)
        #expect(strings.count == Set(strings).count)
        for s in LiteHoleStyle.allCases { #expect(LiteHoleStyle(parameterString: s.parameterString) == s) }
    }
}
