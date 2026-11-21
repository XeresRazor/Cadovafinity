import Testing
import Foundation
@_spi(ParameterInternals) import Cadova
import GridfinityTestSupport
@testable import GridfinityModels

/// Checks the customizer's parameter catalog and the downloads of the real `gridfinity-vase`
/// executable, as `CatalogTests` does for the baseplate (see there for the request format). These
/// tests run the debug executable `.build/debug/gridfinity-vase`; build it first (`swift build`).
@Suite struct VaseCatalogTests {
    typealias Catalog = CatalogTests.Catalog
    typealias Model = CatalogTests.Model
    typealias Parameter = CatalogTests.Parameter
    typealias Option = CatalogTests.Option
    typealias JSONValue = CatalogTests.JSONValue

    enum CatalogError: Error, CustomStringConvertible {
        case failed(Int32), missing
        var description: String {
            switch self {
            case .failed(let status): "gridfinity-vase exited with status \(status)"
            case .missing: "gridfinity-vase has not been built; run `swift build` before `swift test`"
            }
        }
    }

    static let executable = CatalogTests.packageRoot.appending(path: ".build/debug/gridfinity-vase")

    static func temporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "gridfinity-vase-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// Runs the executable with the given request in `directory`.
    static func run(_ body: [String: Any], in directory: URL) throws {
        guard FileManager.default.fileExists(atPath: executable.path) else { throw CatalogError.missing }
        let request = directory.appending(path: "request.json")
        try JSONSerialization.data(withJSONObject: body).write(to: request)
        let process = Process()
        process.executableURL = executable
        process.environment = ProcessInfo.processInfo.environment
            .merging(["CADOVA_CUSTOMIZER_REQUEST": request.path]) { $1 }
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CatalogError.failed(process.terminationStatus) }
    }

    /// The catalog for the given values, by key.
    static func catalog(values: [String: String] = [:]) throws -> Catalog {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let output = directory.appending(path: "catalog.json")
        try run(["listParameters": output.path, "values": values], in: directory)
        return try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: output))
    }

    /// The bin and base tabs of a catalog.
    static func tabs(_ values: [String: String] = [:]) throws -> (bin: Model, base: Model) {
        let catalog = try catalog(values: values)
        try #require(catalog.models.map(\.name) == ["Vase bin", "Vase base"])
        return (catalog.models[0], catalog.models[1])
    }

    /// The catalogs that together list every parameter: the default one (7 mm units, tabs, lip
    /// and scoop on) and one for each millimeter height style.
    static func allCatalogs() throws -> [Catalog] {
        let first = try catalog()
        let style = try #require(first.models[0].parameter("Height style")).key
        return [first,
                try catalog(values: [style: VaseHeightStyle.internalHeight.parameterString]),
                try catalog(values: [style: VaseHeightStyle.externalHeight.parameterString])]
    }

    /// Every parameter by label, from every tab of all the catalogs.
    static func allParameters() throws -> [String: Parameter] {
        var all: [String: Parameter] = [:]
        for catalog in try allCatalogs() {
            for model in catalog.models { for p in model.parameters { all[p.label] = p } }
        }
        return all
    }

    /// The descriptions of the parameters by label, from the raw JSON of the catalogs of the
    /// three height styles (`CatalogTests.Parameter` does not decode them).
    static func parameterDescriptions() throws -> [String: String] {
        let style = try #require(try catalog().models[0].parameter("Height style")).key
        var descriptions: [String: String] = [:]
        for height in VaseHeightStyle.allCases {
            descriptions.merge(try parameterDescriptions(values: [style: height.parameterString])) { a, _ in a }
        }
        return descriptions
    }

    static func parameterDescriptions(values: [String: String]) throws -> [String: String] {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let output = directory.appending(path: "catalog.json")
        try run(["listParameters": output.path, "values": values], in: directory)
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: output)) as? [String: Any])
        var descriptions: [String: String] = [:]
        for model in try #require(json["models"] as? [[String: Any]]) {
            for p in try #require(model["parameters"] as? [[String: Any]]) {
                if let label = p["label"] as? String, let text = p["description"] as? String { descriptions[label] = text }
            }
        }
        return descriptions
    }

    /// The parameter keys by label.
    static func keys() throws -> [String: String] { try allParameters().mapValues(\.key) }

    static let printer = ["Line width", "Layer height", "Bottom layers"]
    static let bin = printer + ["Grid width", "Grid depth", "Height style", "Height", "Compartments", "Tab style",
                                "Funnels", "Stacking lip", "Pinch", "Scoop", "Front inset", "Base attachment", "Color"]
    static let base = printer + ["Magnet holes", "Base attachment", "Color"]

    @Test func `two models with the page metadata and the credits`() throws {
        let catalog = try Self.catalog()
        #expect(catalog.models.map(\.name) == ["Vase bin", "Vase base"])
        #expect(catalog.title == "Gridfinity Spiral Vase Bin")
        #expect(catalog.author == "David Green (port)")
        #expect(catalog.license == "MIT")
        let description = try #require(catalog.description)
        #expect(description.contains("Original Gridfinity system by Zachary Freedman and Voidstar Lab LLC. Spiral vase design from gridfinity-rebuilt-openscad by Kenneth Hodson. This is a port to Swift and Cadova."))
        #expect(description.contains("line width 0.6 mm, layer height 0.35 mm, 3 bottom layers, no top layers"))
        #expect(!description.contains("\u{2014}"))
        for label in try Self.allParameters().keys { #expect(!label.contains("\u{2014}"), "\(label)") }
        let descriptions = try Self.parameterDescriptions()
        #expect(descriptions.count == 20)
        for (label, text) in descriptions { #expect(!text.contains("\u{2014}"), "\(label)") }
    }

    @Test func `the description follows the printer settings`() throws {
        let keys = try Self.keys()
        let line = try #require(keys["Line width"]), layer = try #require(keys["Layer height"])
        let bottom = try #require(keys["Bottom layers"])
        let thin = try Self.catalog(values: [line: "0.4", layer: "0.2", bottom: "5"])
        #expect(thin.description?.contains("line width 0.4 mm, layer height 0.2 mm, 5 bottom layers, no top layers") == true)
        let one = try Self.catalog(values: [bottom: "1"])
        #expect(one.description?.contains("layer height 0.35 mm, 1 bottom layer, no top layers") == true)
        let open = try Self.catalog(values: [bottom: "0"])
        #expect(open.description?.contains("no bottom layers (the bin has no floor), no top layers") == true)
        // The layer is at most the line width, and the description reports what the parts get
        let thick = try Self.catalog(values: [line: "0.4", layer: "0.5"])
        #expect(thick.description?.contains("line width 0.4 mm, layer height 0.4 mm,") == true)
    }

    @Test func `each tab lists the controls its part reads, in order`() throws {
        let (bin, base) = try Self.tabs()
        #expect(bin.labels == Self.bin)
        #expect(base.labels == Self.base)
        // One key per label across all catalogs, so the tabs share the values they both list
        var keys: [String: Set<String>] = [:]
        for catalog in try Self.allCatalogs() {
            for model in catalog.models { for p in model.parameters { keys[p.label, default: []].insert(p.key) } }
        }
        #expect(keys.count == 20)
        for (label, set) in keys { #expect(set.count == 1, "\(label)") }
        #expect(Set(keys.values.map { $0.first! }).count == keys.count)
    }

    @Test func `the controls follow the height style`() throws {
        let keys = try Self.keys()
        let style = try #require(keys["Height style"])
        func expected(_ heights: [String]) -> [String] {
            Self.bin.map { $0 == "Height" ? heights : [$0] }.flatMap { $0 }
        }
        let units = try Self.tabs([style: VaseHeightStyle.sevenMillimeterUnits.parameterString])
        #expect(units.bin.labels == Self.bin)
        let inside = try Self.tabs([style: VaseHeightStyle.internalHeight.parameterString])
        #expect(inside.bin.labels == expected(["Internal height", "Snap to 7 mm"]))
        let overall = try Self.tabs([style: VaseHeightStyle.externalHeight.parameterString])
        #expect(overall.bin.labels == expected(["Overall height", "Snap to 7 mm"]))
        for tabs in [units, inside, overall] { #expect(tabs.base.labels == Self.base) }
    }

    @Test func `conditional controls are listed only when they matter`() throws {
        let keys = try Self.keys()
        let tab = try #require(keys["Tab style"]), lip = try #require(keys["Stacking lip"])
        let scoop = try #require(keys["Scoop"])
        func without(_ label: String) -> [String] { Self.bin.filter { $0 != label } }
        let noTabs = try Self.tabs([tab: VaseTabStyle.none.parameterString])
        #expect(noTabs.bin.labels == without("Funnels"))
        for style in VaseTabStyle.allCases where style != .none {
            #expect(try Self.tabs([tab: style.parameterString]).bin.labels == Self.bin, "\(style)")
        }
        let noLip = try Self.tabs([lip: "false"])
        #expect(noLip.bin.labels == without("Pinch"))
        let noScoop = try Self.tabs([scoop: "false"])
        #expect(noScoop.bin.labels == without("Front inset"))
        let bare = try Self.tabs([tab: VaseTabStyle.none.parameterString, lip: "false", scoop: "false"])
        #expect(bare.bin.labels == Self.bin.filter { !["Funnels", "Pinch", "Front inset"].contains($0) })
        // The base tab never lists the bin's controls
        for tabs in [noTabs, noLip, noScoop, bare] { #expect(tabs.base.labels == Self.base) }
    }

    @Test func `choices list the options in order with their display names`() throws {
        let all = try Self.allParameters()
        func numbered(_ labels: [String]) -> [Option] {
            labels.enumerated().map { Option(label: $1, value: String($0)) }
        }
        #expect(all["Tab style"]?.options == numbered(["Continuous", "Broken", "Auto", "Right", "Center", "Left", "None"]))
        #expect(all["Base attachment"]?.options == numbered(["All cells", "Corners", "Edges", "Auto", "None"]))
        #expect(all["Height style"]?.options == [Option(label: "7 mm units", value: "units"),
                                                 Option(label: "Internal height", value: "internal"),
                                                 Option(label: "Overall height", value: "external")])
        for (label, p) in all { #expect((p.type == "choice") == (p.options != nil), "\(label)") }
    }

    @Test func `the compartments description states the limits`() throws {
        let description = try #require(Self.parameterDescriptions()["Compartments"])
        #expect(description.contains("at most \(VaseLimits.compartmentsPerCell) per grid cell"))
        #expect(description.contains("at most \(VaseLimits.maxSlabs) such blocks"))
        // The example is the tallest, widest bin at the thinnest layer (Task 17: 5 compartments)
        var input = VaseInput.defaults
        input.gridX = VaseLimits.gridSize.upperBound
        input.unitsHeight = VaseLimits.unitsHeight.upperBound
        input.layer = VaseLimits.layer.lowerBound
        input.compartments = VaseLimits.compartments.upperBound
        #expect(input.configuration.compartments == 5)
        #expect(description.contains("tall bins with thin layers allow fewer compartments: 12 units at layer 0.1 mm allows 5."))
    }

    @Test func `defaults, ranges, steps, units and types come from the model library`() throws {
        let all = try Self.allParameters()
        #expect(all.count == 20)
        let d = VaseInput.defaults
        func value(_ label: String) -> JSONValue? { all[label]?.default }
        #expect(value("Line width") == .number(d.nozzle))
        #expect(value("Layer height") == .number(d.layer))
        #expect(value("Bottom layers") == .number(Double(d.bottomLayers)))
        #expect(value("Grid width") == .number(Double(d.gridX)))
        #expect(value("Grid depth") == .number(Double(d.gridY)))
        #expect(value("Height style") == .string(d.heightStyle.parameterString))
        #expect(value("Height") == .number(d.unitsHeight))
        #expect(value("Internal height") == .number(d.internalHeight))
        #expect(value("Overall height") == .number(d.externalHeight))
        #expect(value("Snap to 7 mm") == .bool(d.snapHeight))
        #expect(value("Compartments") == .number(Double(d.compartments)))
        #expect(value("Tab style") == .string(d.tabStyle.parameterString))
        #expect(value("Funnels") == .bool(d.funnel))
        #expect(value("Stacking lip") == .bool(d.lip))
        #expect(value("Pinch") == .bool(d.pinch))
        #expect(value("Scoop") == .bool(d.scoop))
        #expect(value("Front inset") == .bool(d.inset))
        #expect(value("Magnet holes") == .bool(d.magnetHoles))
        #expect(value("Base attachment") == .string(d.baseStyle.parameterString))
        #expect(value("Color") == .string(d.color.parameterString))
        #expect(value("Color") == .string("#ff6347"))

        func range(_ label: String) -> ClosedRange<Double>? {
            guard let p = all[label], let lo = p.minimum, let hi = p.maximum else { return nil }
            return lo...hi
        }
        func doubles(_ r: ClosedRange<Int>) -> ClosedRange<Double> { Double(r.lowerBound)...Double(r.upperBound) }
        let ranges: [String: ClosedRange<Double>] = [
            "Line width": VaseLimits.nozzle, "Layer height": VaseLimits.layer,
            "Bottom layers": doubles(VaseLimits.bottomLayers),
            "Grid width": doubles(VaseLimits.gridSize), "Grid depth": doubles(VaseLimits.gridSize),
            "Height": VaseLimits.unitsHeight, "Internal height": VaseLimits.internalHeight,
            "Overall height": VaseLimits.externalHeight, "Compartments": doubles(VaseLimits.compartments),
        ]
        for (label, p) in all {
            #expect(range(label) == ranges[label], "\(label)")
            if ranges[label] == nil { #expect(p.minimum == nil && p.maximum == nil, "\(label)") }
        }

        let steps: [String: Double] = ["Line width": 0.05, "Layer height": 0.05,
                                       "Height": 1, "Internal height": 1, "Overall height": 1]
        for (label, p) in all { #expect(p.step == steps[label], "\(label)") }

        let units = ["Line width": "mm", "Layer height": "mm", "Bottom layers": "layers",
                     "Grid width": "cells", "Grid depth": "cells", "Height": "units",
                     "Internal height": "mm", "Overall height": "mm", "Compartments": "compartments"]
        for (label, p) in all { #expect(p.unit == units[label], "\(label)") }

        let types = ["Bottom layers": "integer", "Grid width": "integer", "Grid depth": "integer",
                     "Compartments": "integer",
                     "Snap to 7 mm": "boolean", "Funnels": "boolean", "Stacking lip": "boolean", "Pinch": "boolean",
                     "Scoop": "boolean", "Front inset": "boolean", "Magnet holes": "boolean",
                     "Height style": "choice", "Tab style": "choice", "Base attachment": "choice",
                     "Color": "color"]
        for (label, p) in all { #expect(p.type == (types[label] ?? "number"), "\(label)") }
    }

    /// The download of a model for the given values, with its bounds and its 3MF model XML.
    static func download(_ model: String, _ values: [String: String] = [:]) throws -> (min: [Double], max: [Double], xml: String) {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try run(["model": model, "output": directory.path, "values": values], in: directory)
        return try CatalogTests.meshBounds(of: directory.appending(path: "\(model).3mf"))
    }

    @Test(arguments: [3, 0])
    func `the bin download sits on the bed`(_ bottomLayers: Int) async throws {
        let keys = try Self.keys()
        let (lo, hi, xml) = try Self.download("Vase bin", [try #require(keys["Bottom layers"]): String(bottomLayers)])
        var input = VaseInput.defaults
        input.bottomLayers = bottomLayers
        // The download uses Cadova's default segmentation, so the lip's rounded top is measured
        // with it too: at the 64 segments of `measure` the top is 0.0003 mm higher.
        let geometry = VaseDesign(input.configuration).placedBin()
        let top = try #require(try await ModelFileGenerator.evaluate { await $0.bounds(of: geometry) }).maximum.z
        #expect(abs(lo[2]) < 1e-6, "\(lo[2])")
        #expect(abs(hi[2] - top) < 1e-6, "\(hi[2]) vs \(top)")
        #expect(xml.contains(#"name="Vase bin""#))
        #expect(xml.contains(##"color="#ff6347""##))
    }

    @Test func `the base download sits on the bed`() throws {
        let (lo, hi, xml) = try Self.download("Vase base")
        let geometry = VaseGeometry(VaseInput.defaults.configuration)
        #expect(abs(lo[2]) < 1e-6, "\(lo[2])")
        #expect(abs(hi[2] - (geometry.d.hBase + geometry.dBottom)) < 1e-6, "\(hi[2])")
        #expect(xml.contains(#"name="Vase base""#))
        #expect(xml.contains(##"color="#ff6347""##))
    }

    @Test func `the bin download keeps the magic slice`() throws {
        let (_, _, xml) = try Self.download("Vase bin")
        var onPlane = 0, onOffset = 0
        for match in xml.matches(of: /<vertex x="([^"]+)" y="([^"]+)" z="([^"]+)"/) {
            let x = Double(match.1)!, y = Double(match.2)!
            guard x > 19 else { continue }
            if abs(y) < 1e-6 { onPlane += 1 }
            if abs(y - 0.001) < 1e-6 { onOffset += 1 }
        }
        // Both faces of the 0.001 mm slice survive the export's number format
        #expect(onPlane > 0, "no vertices at y = 0")
        #expect(onOffset > 0, "no vertices at y = 0.001")
    }
}
