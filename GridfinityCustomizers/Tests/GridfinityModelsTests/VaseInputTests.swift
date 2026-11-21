import Testing
@_spi(ParameterInternals) import Cadova
import GridfinityRebuilt
@testable import GridfinityModels

struct VaseInputTests {
    @Test func `the defaults give the validated default configuration`() {
        let i = VaseInput.defaults
        #expect(i == VaseInput())
        #expect(i.configuration == VaseConfiguration().validated())
        #expect(i.configuration == VaseConfiguration())
    }

    @Test func `every setting reaches the configuration`() {
        var i = VaseInput()
        i.nozzle = 0.4; i.layer = 0.2; i.bottomLayers = 5
        i.gridX = 3; i.gridY = 2
        i.compartments = 4
        i.tabStyle = .broken
        i.funnel = false
        i.magnetHoles = false
        i.baseStyle = .corners
        let c = i.configuration
        #expect(c.nozzle == 0.4 && c.layer == 0.2 && c.bottomLayers == 5)
        #expect(c.gridX == 3 && c.gridY == 2)
        #expect(c.compartments == 4)
        #expect(c.tabStyle == .broken)
        #expect(!c.funnel)
        #expect(!c.magnetHoles)
        #expect(c.baseStyle == .corners)
        // The toggles that the input passes through on their own.
        #expect(c.lip && c.pinch && c.scoop && c.inset)
    }

    @Test(arguments: VaseTabStyle.allCases)
    func `every tab style reaches the configuration`(_ style: VaseTabStyle) {
        var i = VaseInput(); i.tabStyle = style
        #expect(i.configuration.tabStyle == style)
    }

    @Test(arguments: VaseBaseStyle.allCases)
    func `every base style reaches the configuration`(_ style: VaseBaseStyle) {
        var i = VaseInput(); i.baseStyle = style
        #expect(i.configuration.baseStyle == style)
    }

    @Test func `the true toggles reach the configuration`() {
        var i = VaseInput()
        i.funnel = true; i.magnetHoles = true
        #expect(i.configuration.funnel && i.configuration.magnetHoles)
        i.funnel = false
        #expect(!i.configuration.funnel && i.configuration.magnetHoles)
        i.funnel = true; i.magnetHoles = false
        #expect(i.configuration.funnel && !i.configuration.magnetHoles)
    }

    @Test func `each height style takes its own field and sets the mode`() {
        var i = VaseInput()
        i.unitsHeight = 4; i.internalHeight = 20; i.externalHeight = 50
        i.heightStyle = .sevenMillimeterUnits
        #expect(i.configuration.gridZ == 4 && i.configuration.heightMode == .units)
        i.heightStyle = .internalHeight
        #expect(i.configuration.gridZ == 20 && i.configuration.heightMode == .internalMillimeters)
        i.heightStyle = .externalHeight
        #expect(i.configuration.gridZ == 50 && i.configuration.heightMode == .externalMillimeters)
    }

    @Test func `the height style modes`() {
        #expect(VaseHeightStyle.sevenMillimeterUnits.mode == .units)
        #expect(VaseHeightStyle.internalHeight.mode == .internalMillimeters)
        #expect(VaseHeightStyle.externalHeight.mode == .externalMillimeters)
    }

    @Test func `the units style never snaps`() {
        var i = VaseInput()
        i.heightStyle = .sevenMillimeterUnits
        i.snapHeight = true
        #expect(!i.configuration.snapHeight)
        i.snapHeight = false
        #expect(!i.configuration.snapHeight)
    }

    @Test(arguments: [VaseHeightStyle.internalHeight, .externalHeight])
    func `the millimeter styles pass the snap setting`(_ style: VaseHeightStyle) {
        var i = VaseInput()
        i.heightStyle = style
        i.snapHeight = true
        #expect(i.configuration.snapHeight)
        i.snapHeight = false
        #expect(!i.configuration.snapHeight)
    }

    @Test func `without the lip there is no pinch`() {
        var i = VaseInput()
        i.lip = false; i.pinch = true
        #expect(!i.configuration.lip && !i.configuration.pinch)
        i.lip = false; i.pinch = false
        #expect(!i.configuration.lip && !i.configuration.pinch)
        i.lip = true; i.pinch = false
        #expect(i.configuration.lip && !i.configuration.pinch)
        i.lip = true; i.pinch = true
        #expect(i.configuration.lip && i.configuration.pinch)
    }

    @Test func `without the scoop there is no inset`() {
        var i = VaseInput()
        i.scoop = false; i.inset = true
        #expect(!i.configuration.scoop && !i.configuration.inset)
        i.scoop = false; i.inset = false
        #expect(!i.configuration.scoop && !i.configuration.inset)
        i.scoop = true; i.inset = false
        #expect(i.configuration.scoop && !i.configuration.inset)
        i.scoop = true; i.inset = true
        #expect(i.configuration.scoop && i.configuration.inset)
    }

    @Test func `the settings the page does not offer keep their defaults`() {
        var i = VaseInput()
        i.lip = false; i.heightStyle = .externalHeight; i.gridX = 4
        let c = i.configuration, o = VaseConfiguration()
        #expect(c.keepTabsAboveBed)
        #expect(c.tabAngle == o.tabAngle)
        #expect(c.lipHeightAllowance == o.lipHeightAllowance)
    }

    @Test func `out-of-range input is validated`() {
        var i = VaseInput()
        i.nozzle = 2; i.layer = 0.01; i.bottomLayers = 40
        i.gridX = 10; i.gridY = 0
        i.unitsHeight = 30
        i.compartments = 50
        var c = i.configuration
        #expect(c.nozzle == 1.0 && c.layer == 0.1 && c.bottomLayers == 10)
        #expect(c.gridX == 6 && c.gridY == 1)
        #expect(c.gridZ == 12)
        // 12 units at layer 0.1 over 10 bottom layers: 779 slabs per divider, so the slab cap
        // allows three dividers.
        #expect(c.compartments == 4)
        #expect(c == c.validated())

        i = VaseInput()
        i.compartments = 5
        #expect(i.configuration.compartments == 3)
        i.layer = 0.8; i.nozzle = 0.3
        #expect(i.configuration.layer == 0.3)

        i = VaseInput()
        i.heightStyle = .internalHeight; i.internalHeight = 1000
        c = i.configuration
        #expect(c.gridZ == VaseLimits.internalHeight.upperBound)
        i.heightStyle = .externalHeight; i.externalHeight = -5
        c = i.configuration
        #expect(c.gridZ == VaseLimits.externalHeight.lowerBound)
        // The units field is clamped to the units range, not to a millimeter range.
        i.heightStyle = .sevenMillimeterUnits; i.unitsHeight = 40
        #expect(i.configuration.gridZ == 12)
    }

    @Test(arguments: VaseHeightStyle.allCases)
    func `the default heights are in range and describe a 6 unit bin`(_ style: VaseHeightStyle) {
        let d = VaseInput.defaults
        #expect(VaseLimits.unitsHeight.contains(d.unitsHeight))
        #expect(VaseLimits.internalHeight.contains(d.internalHeight))
        #expect(VaseLimits.externalHeight.contains(d.externalHeight))
        var i = d
        i.heightStyle = style
        #expect(abs(VaseGeometry(i.configuration).rawHeight - 42) < 1e-9)
        #expect(abs(VaseGeometry(i.configuration).height - VaseGeometry(VaseConfiguration()).height) < 1e-9)
    }

    @Test func `the height styles have the gridz_define raw values`() {
        #expect(VaseHeightStyle.allCases.map(\.rawValue) == ["units", "internal", "external"])
    }

    @Test func `choices have unique raw values and display names in order`() {
        func check<T: ParameterChoice & Equatable>(_ type: T.Type, _ names: [String]) {
            #expect(T.allCases.map { $0.parameterString }.count == Set(T.allCases.map { $0.parameterString }).count)
            #expect(T.allCases.map(\.displayName) == names)
            for c in T.allCases { #expect(T(parameterString: c.parameterString) == c) }
        }
        check(VaseTabStyle.self, ["Continuous", "Broken", "Auto", "Right", "Center", "Left", "None"])
        check(VaseBaseStyle.self, ["All cells", "Corners", "Edges", "Auto", "None"])
        check(VaseHeightStyle.self, ["7 mm units", "Internal height", "Overall height"])
    }

    @Test func `the default color is tomato`() {
        #expect(VaseInput.defaults.color.parameterString == "#ff6347")
        #expect(VaseInput.defaults.color == Color(hex: "#FF6347"))
    }
}
