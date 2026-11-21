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
    }(), {
        var c = BinConfiguration()
        c.interior = .compartments; c.gridX = 1; c.gridY = 0.4; c.compartmentsX = 9; c.compartmentsY = 9
        return c
    }(), {
        var c = BinConfiguration()
        c.interior = .cylinders; c.gridX = 6; c.gridY = 6; c.cylindersX = 30; c.cylindersY = 30
        c.cylinderHeight = 99; c.cylinderOrientation = .y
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
        #expect(BinLimits.heightRange(for: .units) == 2.0...12.0)
        #expect(BinLimits.heightRange(for: .internalMillimeters) == 6.8...76.8)
        #expect(BinLimits.heightRange(for: .externalMillimeters) == 14.0...84.0)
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
        // Without tabs; with a tab that spans the compartment, Y has its own cap (Q30)
        var c = BinConfiguration()
        c.interior = .compartments; c.tabStyle = .none
        c.gridX = grid; c.gridY = grid; c.compartmentsX = count; c.compartmentsY = count
        let v = c.validated()
        #expect(v.compartmentsX == expected && v.compartmentsY == expected)
    }

    @Test func `the compartment cap uses the validated grid size`() {
        var c = BinConfiguration()
        c.interior = .compartments; c.tabStyle = .none
        // 0.2 cells become 0.5, which holds 2 compartments, not 0.
        c.gridX = 0.2; c.compartmentsX = 4
        // 1.3 cells become 1.5, which holds 6.
        c.gridY = 1.3; c.compartmentsY = 6
        let v = c.validated()
        #expect(v.compartmentsX == 2 && v.compartmentsY == 6)
    }

    /// Q30, from OpenSCAD sections of 1x1, 1.5x1, 2x1 and 0.5 deep bins: a tab that spans the
    /// compartment closes compartments at 3 or more per cell along Y; at 2 per cell they stay open.
    /// Arguments: grid X, grid Y, compartments X, requested Y, tab style, units, expected Y.
    @Test(arguments: [
        (1.0, 1.0, 1, 4, TabStyle.auto, 6.0, 2), (1.0, 1.0, 1, 3, .auto, 6.0, 2), (1.0, 1.0, 1, 2, .auto, 6.0, 2),
        (1.0, 1.0, 4, 4, .auto, 6.0, 2), (1.0, 1.0, 4, 4, .left, 6.0, 2), (1.0, 1.0, 1, 4, .full, 6.0, 2),
        (1.5, 1.5, 2, 6, .center, 12.0, 3), (2.0, 2.0, 2, 8, .auto, 3.0, 4), (6.0, 6.0, 8, 8, .auto, 12.0, 8),
        // No tab, or no tabs at all under 3 units (Q26): four per cell
        (1.0, 1.0, 1, 4, .none, 6.0, 4), (1.0, 1.0, 1, 4, .auto, 2.0, 4), (1.5, 1.5, 1, 6, .full, 2.0, 6),
        // 51 mm wide is under the partial-tab threshold, so the tab spans the compartment
        (5.0, 1.0, 4, 4, .auto, 6.0, 2),
        // Compartments over 53.2 mm wide with a partial tab stay open beside it: four per cell
        (2.0, 1.0, 1, 4, .auto, 6.0, 4), (1.5, 1.0, 1, 4, .left, 6.0, 4), (4.0, 1.0, 3, 4, .center, 6.0, 4),
        // ... but a full tab spans them
        (2.0, 1.0, 1, 4, .full, 6.0, 2), (2.0, 1.0, 2, 4, .auto, 6.0, 2),
    ])
    func `a tab that spans the compartment allows two compartments per cell along Y`(
        _ gx: Double, _ gy: Double, _ nx: Int, _ ny: Int, _ tab: TabStyle, _ gz: Double, _ expected: Int
    ) {
        var c = BinConfiguration()
        c.interior = .compartments
        c.gridX = gx; c.gridY = gy; c.gridZ = gz; c.compartmentsX = nx; c.compartmentsY = ny; c.tabStyle = tab
        let v = c.validated()
        #expect(v.compartmentsY == expected)
        #expect(v.compartmentsX == nx && v.tabStyle == tab)
    }

    @Test func `the tab test follows block_cutter`() {
        var c = BinConfiguration()
        c.interior = .compartments; c.gridX = 1; c.gridY = 1
        #expect(abs(BinDesign(c).compartmentWidth - 39.6) < 1e-9 && abs(BinDesign(c).compartmentDepth - 39.6) < 1e-9)
        c.compartmentsY = 3
        #expect(abs(BinDesign(c).compartmentDepth - 12.4) < 1e-9)
        #expect(BinDesign(c).tabSpansCompartmentWidth)
        // Over 53.2 mm a narrower tab is partial: 4 cells in 3 compartments are 54.4 mm wide
        c.gridX = 4; c.compartmentsX = 3
        #expect(abs(BinDesign(c).compartmentWidth - 54.4) < 1e-9 && !BinDesign(c).tabSpansCompartmentWidth)
        c.tabStyle = .full
        #expect(BinDesign(c).tabSpansCompartmentWidth && BinDesign(c).tabClosesShallowCompartments)
        c.scoop = 0
        #expect(BinDesign(c).tabSpansCompartmentWidth && !BinDesign(c).tabClosesShallowCompartments)
        c.scoop = 0.1; c.tabStyle = .none
        #expect(!BinDesign(c).tabSpansCompartmentWidth && !BinDesign(c).tabClosesShallowCompartments)
    }

    /// Q30: without a scoop OpenSCAD leaves every compartment open under any tab (1x1 with 3 and
    /// 4 per cell at 3, 6 and 12 units and every lip style, 1x1 4 x 4, 2x2 2 x 8 with Full tabs),
    /// so Y keeps four per cell. A scoop of 0.1 already closes 1.5 x 1.5 cells with 6 per axis.
    /// Arguments: scoop, grid, compartments Y requested, expected.
    @Test(arguments: [(0.0, 1.0, 4, 4), (0.0, 2.0, 8, 8), (0.0, 1.5, 6, 6), (0.1, 1.5, 6, 3), (0.1, 1.0, 4, 2)])
    func `without a scoop the tab leaves four compartments per cell along Y`(
        _ scoop: Double, _ grid: Double, _ ny: Int, _ expected: Int
    ) {
        var c = BinConfiguration()
        c.interior = .compartments; c.gridX = 1; c.gridY = grid; c.gridZ = 6
        c.compartmentsX = 4; c.compartmentsY = ny; c.tabStyle = .full; c.scoop = scoop
        let v = c.validated()
        #expect(v.compartmentsY == expected && v.tabStyle == .full && v.scoop == scoop)
    }

    /// Q30: half a cell deep, the one compartment (18.6 mm) is closed by a spanning tab under the
    /// regular lip with a scoop, so that tab goes; the count then has the four-per-cell cap. A
    /// partial tab on a wide compartment stays, and so does any tab without a scoop or without the
    /// regular lip (OpenSCAD leaves those open).
    @Test(arguments: [(1.0, TabStyle.auto, TabStyle.none), (1.0, .full, .none), (1.0, .center, .none),
                      (2.0, .auto, .auto), (2.0, .left, .left), (2.0, .full, .none)])
    func `a bin half a cell deep loses a tab that spans its compartment`(_ gx: Double, _ tab: TabStyle, _ expected: TabStyle) {
        var c = BinConfiguration()
        c.interior = .compartments
        c.gridX = gx; c.gridY = 0.5; c.compartmentsY = 2; c.tabStyle = tab
        let v = c.validated()
        #expect(v.tabStyle == expected)
        #expect(v.compartmentsY == 2)
        // One cell deep keeps the tab
        c.gridY = 1
        #expect(c.validated().tabStyle == tab)
        // Without a scoop, or without the regular lip, the tab stays
        c.gridY = 0.5; c.scoop = 0
        #expect(c.validated().tabStyle == tab)
        c.scoop = 1; c.lipStyle = .removed
        #expect(c.validated().tabStyle == tab)
        c.lipStyle = .removedKeepHeight
        #expect(c.validated().tabStyle == tab)
        // ... except in the original's wall, which keeps the lip for every lip style (Q21)
        c.lipStyleShapesWall = false
        #expect(c.validated().tabStyle == expected)
        // Other interiors keep their unused tab style
        c.lipStyleShapesWall = true; c.lipStyle = .regular; c.interior = .cylinders
        #expect(c.validated().tabStyle == tab)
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
        #expect(v.cylindersX == 1 && v.cylindersY == 10)
        #expect(v.cylinderDiameter == 1 && v.cylinderHeight == 0.5 && v.cylinderDepth == 0)
        c.cylindersX = 20; c.cylindersY = -2
        c.cylinderDiameter = 41; c.cylinderHeight = 81; c.cylinderDepth = 81
        v = c.validated()
        #expect(v.cylindersX == 10 && v.cylindersY == 1)
        #expect(v.cylinderDiameter == 40 && v.cylinderHeight == 80 && v.cylinderDepth == 80)
    }

    /// Arguments: grid, cylinders X, cylinders Y, cylinder height, orientation, overlapping pairs.
    @Test(arguments: [
        // 6 cells: spacing 250 / n. 160 mm cylinders overlap 3 neighbors at 6 (41.7 mm apart)
        (6.0, 6, 10, 80.0, CylinderOrientation.x, 120), (6.0, 5, 10, 80.0, .x, 90), (6.0, 10, 4, 80.0, .y, 50),
        (6.0, 4, 8, 80.0, .y, 100), (6.0, 12, 12, 80.0, .x, 672), (6.0, 10, 10, 80.0, .z, 0),
        // 25 mm apart, 40 mm long: only neighbors overlap; 10 mm long: none
        (6.0, 10, 10, 20.0, .x, 90), (6.0, 10, 10, 5.0, .x, 0), (6.0, 1, 10, 80.0, .x, 0),
        // 25 mm apart and 25 mm long: the ends touch, no overlap
        (6.0, 10, 10, 12.5, .x, 0), (6.0, 10, 10, 12.6, .x, 90),
        // 3 cells: 12.4 mm apart at 10, so 160 mm cylinders overlap all the others in the row
        (3.0, 10, 1, 80.0, .x, 45),
        // 1 cell: (42 - 2) / 2 = 20 mm apart, so 20.4 mm cylinders overlap and 19.6 mm ones do not
        (1.0, 2, 1, 10.2, .x, 1), (1.0, 2, 1, 9.8, .x, 0), (1.0, 1, 2, 10.2, .y, 1),
    ])
    func `overlapping cylinder pairs`(_ g: Double, _ cx: Int, _ cy: Int, _ h: Double, _ o: CylinderOrientation, _ pairs: Int) {
        var c = BinConfiguration()
        c.interior = .cylinders; c.gridX = g; c.gridY = g
        c.cylindersX = cx; c.cylindersY = cy; c.cylinderHeight = h; c.cylinderOrientation = o
        #expect(BinDesign(c).overlappingCylinderPairs == pairs)
    }

    /// Arguments: grid, requested X, requested Y, cylinder height, orientation, expected X, expected Y.
    @Test(arguments: [
        (6.0, 10, 10, 80.0, CylinderOrientation.x, 5, 10), (6.0, 10, 10, 80.0, .y, 10, 5),
        (6.0, 4, 10, 80.0, .y, 4, 8), (6.0, 10, 10, 20.0, .x, 10, 10), (6.0, 10, 10, 80.0, .z, 10, 10),
        (6.0, 12, 12, 80.0, .x, 5, 10), (3.0, 10, 3, 80.0, .x, 8, 3), (2.0, 10, 10, 1.0, .y, 10, 10),
    ])
    func `cylinders along an axis are lowered to the overlap cap`(
        _ g: Double, _ cx: Int, _ cy: Int, _ h: Double, _ o: CylinderOrientation, _ ex: Int, _ ey: Int
    ) {
        var c = BinConfiguration()
        c.interior = .cylinders; c.gridX = g; c.gridY = g
        c.cylindersX = cx; c.cylindersY = cy; c.cylinderHeight = h; c.cylinderOrientation = o
        let v = c.validated()
        #expect(v.cylindersX == ex && v.cylindersY == ey)
        #expect(BinDesign(v).overlappingCylinderPairs <= 100)
    }

    /// The cost proxy behind the cylinder limits: no validated configuration has more than
    /// `maxOverlappingCylinderPairs` (100) overlapping pairs, over the whole grid of counts,
    /// cylinder lengths, grid sizes and orientations.
    @Test func `every validated cylinder bin stays under the overlap cap`() {
        #expect(BinLimits.maxOverlappingCylinderPairs == 100)
        var worst = 0
        for g in stride(from: 0.5, through: 6.0, by: 0.5) {
            for h in [0.5, 5, 10, 12.5, 13, 20, 25, 40, 60, 80] {
                for o in CylinderOrientation.allCases {
                    for n in 1...14 {
                        for m in [1, 5, 10, 14] {
                            var c = BinConfiguration()
                            c.interior = .cylinders; c.gridX = g; c.gridY = g; c.cylinderHeight = h
                            c.cylinderOrientation = o; c.cylindersX = n; c.cylindersY = m
                            let v = c.validated()
                            #expect(v.cylindersX <= 10 && v.cylindersY <= 10)
                            worst = max(worst, BinDesign(v).overlappingCylinderPairs)
                        }
                    }
                }
            }
        }
        #expect(worst <= 100)
        // The cap is reached, so it is the binding limit
        #expect(worst >= 90)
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
