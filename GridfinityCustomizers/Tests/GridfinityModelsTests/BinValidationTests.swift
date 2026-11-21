import Testing
import GridfinityRebuilt
@testable import GridfinityModels

/// Equal in every field `validated()` touches, and in the fields it never touches.
private func same(_ a: BinConfiguration, _ b: BinConfiguration) -> Bool {
    a.gridX == b.gridX && a.gridY == b.gridY && a.gridZ == b.gridZ && a.heightMode == b.heightMode
        && a.snapHeight == b.snapHeight && a.lipStyle == b.lipStyle && a.interior == b.interior
        && a.compartmentsX == b.compartmentsX && a.compartmentsY == b.compartmentsY
        && a.tabStyle == b.tabStyle && a.scoop == b.scoop
        && a.cylindersX == b.cylindersX && a.cylindersY == b.cylindersY
        && a.cylinderDiameter == b.cylinderDiameter && a.cylinderHeight == b.cylinderHeight
        && a.cylinderDepth == b.cylinderDepth && a.cylinderOrientation == b.cylinderOrientation
        && a.internalHeight == b.internalHeight && a.holeStyle == b.holeStyle
        && a.onlyCorners == b.onlyCorners && a.baseDivisionX == b.baseDivisionX
        && a.baseDivisionY == b.baseDivisionY && a.lipStyleShapesWall == b.lipStyleShapesWall
}

struct BinValidationTests {
    static func largest() -> BinConfiguration {
        var c = BinConfiguration()
        c.gridX = 6; c.gridY = 6; c.gridZ = 12
        c.interior = .compartments
        c.compartmentsX = BinLimits.compartments.upperBound; c.compartmentsY = BinLimits.compartments.upperBound
        c.tabStyle = .left; c.scoop = 0.5; c.holeStyle = .magnetAndScrew; c.onlyCorners = true
        c.baseDivisionX = BinLimits.baseDivision; c.baseDivisionY = BinLimits.baseDivision; c.snapHeight = true
        return c
    }

    static func cylinderBin() -> BinConfiguration {
        var c = BinConfiguration()
        c.gridX = 2.5; c.gridY = 1.5; c.gridZ = 40; c.heightMode = .internalMillimeters
        c.interior = .cylinders; c.cylindersX = 4; c.cylindersY = 2
        c.cylinderDiameter = 12; c.cylinderHeight = 5; c.cylinderDepth = 3; c.cylinderOrientation = .x
        c.holeStyle = .magnet; c.lipStyle = .removedKeepHeight
        return c
    }

    static func solidBin() -> BinConfiguration {
        var c = BinConfiguration()
        c.gridZ = 42; c.heightMode = .externalMillimeters; c.internalHeight = 10
        return c
    }

    static let inRange: [BinConfiguration] = [BinConfiguration(), largest(), cylinderBin(), solidBin()]

    @Test(arguments: inRange)
    func `in-range configurations are unchanged`(_ c: BinConfiguration) {
        #expect(same(c.validated(), c))
    }

    @Test(arguments: inRange + [{
        var c = BinConfiguration()
        c.gridX = 0.2; c.gridY = 99; c.gridZ = -3; c.compartmentsX = 40; c.compartmentsY = 0
        c.scoop = 7; c.internalHeight = 500; c.onlyCorners = true; c.holeStyle = .refined
        c.cylindersX = 0; c.cylinderDiameter = 100; c.cylinderHeight = -1; c.cylinderDepth = 90
        c.baseDivisionX = .four; c.baseDivisionY = .three
        return c
    }()])
    func `validated is idempotent`(_ c: BinConfiguration) {
        let v = c.validated()
        #expect(same(v.validated(), v))
    }

    @Test(arguments: [(0.2, 0.5), (1.3, 1.5), (7.0, 6.0), (-1.0, 0.5), (1.2, 1.0), (1.25, 1.5), (2.0, 2.0)])
    func `grid sizes are clamped and rounded to half cells`(_ value: Double, _ expected: Double) {
        var c = BinConfiguration()
        c.gridX = value; c.gridY = value
        let v = c.validated()
        #expect(v.gridX == expected && v.gridY == expected)
    }

    @Test func `the height ranges follow the mode`() {
        #expect(BinLimits.heightRange(for: .units) == BinLimits.unitsHeight)
        #expect(BinLimits.heightRange(for: .internalMillimeters) == BinLimits.internalHeight)
        #expect(BinLimits.heightRange(for: .externalMillimeters) == BinLimits.externalHeight)
    }

    @Test(arguments: [
        (HeightMode.units, 1.0, 2.0), (.units, 13.0, 12.0), (.units, 4.5, 4.5),
        (.internalMillimeters, 0.0, 6.8), (.internalMillimeters, 100.0, 76.8), (.internalMillimeters, 20.0, 20.0),
        (.externalMillimeters, 5.0, 14.0), (.externalMillimeters, 90.0, 84.0), (.externalMillimeters, 50.0, 50.0),
    ])
    func `heights are clamped per mode`(_ mode: HeightMode, _ value: Double, _ expected: Double) {
        var c = BinConfiguration()
        c.heightMode = mode; c.gridZ = value
        #expect(c.validated().gridZ == expected)
    }

    @Test func `the lip-removed overall height is raised by the lip`() {
        var c = BinConfiguration()
        c.heightMode = .externalMillimeters; c.lipStyle = .removed; c.gridZ = 14
        let v = c.validated()
        #expect(abs(v.gridZ - 17.548) < 1e-9)
        #expect(abs(BinDesign(v).storageHeight - 9) < 1e-9)
        // Above the raised minimum the height is kept, and the maximum stays 84.
        c.gridZ = 30
        #expect(c.validated().gridZ == 30)
        c.gridZ = 90
        #expect(c.validated().gridZ == 84)
        // Other lip styles keep the plain minimum.
        c.lipStyle = .removedKeepHeight; c.gridZ = 14
        #expect(c.validated().gridZ == 14)
    }

    @Test(arguments: [HeightMode.units, .internalMillimeters, .externalMillimeters],
          [LipStyle.regular, .removed, .removedKeepHeight])
    func `every bin keeps a 9 mm storage height at the lower bounds`(_ mode: HeightMode, _ lip: LipStyle) {
        for snap in [false, true] {
            var c = BinConfiguration()
            c.heightMode = mode; c.lipStyle = lip; c.snapHeight = snap; c.gridZ = -10
            let v = c.validated()
            #expect(BinDesign(v).storageHeight >= BinLimits.minimumStorageHeight - 1e-9)
        }
    }

    @Test(arguments: [
        (0, 3.0, 1), (9, 3.0, 8), (4, 0.5, 2), (12, 6.0, 8), (8, 6.0, 8), (8, 2.0, 8), (3, 0.5, 2),
        (2, 0.5, 2), (5, 1.0, 4), (6, 1.5, 6), (7, 1.5, 6), (-3, 2.0, 1),
    ])
    func `compartments are clamped to the maximum and four per cell`(_ count: Int, _ grid: Double, _ expected: Int) {
        var c = BinConfiguration()
        c.interior = .compartments
        c.gridX = grid; c.gridY = grid; c.compartmentsX = count; c.compartmentsY = count
        let v = c.validated()
        #expect(v.compartmentsX == expected && v.compartmentsY == expected)
    }

    @Test func `the compartment cap uses the validated grid size`() {
        var c = BinConfiguration()
        // 0.2 cells become 0.5, which holds 2 compartments, not 0.
        c.gridX = 0.2; c.compartmentsX = 4
        // 1.3 cells become 1.5, which holds 6.
        c.gridY = 1.3; c.compartmentsY = 6
        let v = c.validated()
        #expect(v.compartmentsX == 2 && v.compartmentsY == 6)
    }

    @Test func `the compartment maximum is 8 per axis`() {
        #expect(BinLimits.compartments == 1...8)
    }

    @Test(arguments: [(-0.5, 0.0), (1.5, 1.0), (0.3, 0.3), (0.0, 0.0), (1.0, 1.0)])
    func `the scoop is clamped to 0 to 1`(_ value: Double, _ expected: Double) {
        var c = BinConfiguration()
        c.scoop = value
        #expect(c.validated().scoop == expected)
    }

    @Test func `cylinder counts and sizes are clamped`() {
        var c = BinConfiguration()
        c.interior = .cylinders
        c.cylindersX = 0; c.cylindersY = 13
        c.cylinderDiameter = 0.5; c.cylinderHeight = 0.1; c.cylinderDepth = -1
        var v = c.validated()
        #expect(v.cylindersX == 1 && v.cylindersY == 12)
        #expect(v.cylinderDiameter == 1 && v.cylinderHeight == 0.5 && v.cylinderDepth == 0)
        c.cylindersX = 20; c.cylindersY = -2
        c.cylinderDiameter = 41; c.cylinderHeight = 81; c.cylinderDepth = 81
        v = c.validated()
        #expect(v.cylindersX == 12 && v.cylindersY == 1)
        #expect(v.cylinderDiameter == 40 && v.cylinderHeight == 80 && v.cylinderDepth == 80)
    }

    @Test func `the internal height is kept under the storage height for a solid bin`() {
        var c = BinConfiguration()
        c.interior = .solid
        #expect(BinDesign(c).storageHeight == 37)
        c.internalHeight = 10
        #expect(c.validated().internalHeight == 10)
        c.internalHeight = 50
        #expect(abs(c.validated().internalHeight - 36.9) < 1e-9)
        c.internalHeight = -5
        #expect(c.validated().internalHeight == 0)
        // The cap follows the validated height: 13 units become 12 (79 mm storage).
        c.gridZ = 13; c.internalHeight = 100
        #expect(abs(c.validated().internalHeight - 78.9) < 1e-9)
    }

    @Test(arguments: [BinInterior.compartments, .cylinders])
    func `the internal height is zeroed for compartments and cylinders`(_ interior: BinInterior) {
        var c = BinConfiguration()
        c.interior = interior; c.internalHeight = 10
        #expect(c.validated().internalHeight == 0)
    }

    @Test(arguments: BinHoleStyle.allCases)
    func `only corners is kept for hole styles 1 to 3`(_ style: BinHoleStyle) {
        var c = BinConfiguration()
        c.holeStyle = style; c.onlyCorners = true
        let kept = [BinHoleStyle.magnet, .magnetAndScrew, .magnetAndScrewSlit].contains(style)
        #expect(c.validated().onlyCorners == kept)
        c.onlyCorners = false
        #expect(c.validated().onlyCorners == false)
    }

    @Test(arguments: BaseDivision.allCases)
    func `base divisions above 2 are lowered to 2`(_ division: BaseDivision) {
        #expect(BinLimits.baseDivision == .two)
        var c = BinConfiguration()
        c.baseDivisionX = division; c.baseDivisionY = division
        let v = c.validated()
        let expected = division.rawValue > 2 ? BaseDivision.two : division
        #expect(v.baseDivisionX == expected && v.baseDivisionY == expected)
    }

    @Test func `the wall flag is kept`() {
        #expect(BinConfiguration().validated().lipStyleShapesWall)
        #expect(BinConfiguration.openSCADOriginal.validated().lipStyleShapesWall == false)
    }
}
