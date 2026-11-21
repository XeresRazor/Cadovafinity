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

    /// The values of the catalogs that together list every parameter: the default one (7 mm
    /// units, tabs, lip and scoop on), one for each millimeter height style, and one with a single
    /// compartment, wide enough for funnels.
    static func allValues() throws -> [[String: String]] {
        let first = try catalog().models[0]
        let style = try #require(first.parameter("Height style")).key
        let compartments = try #require(first.parameter("Compartments")).key
        return [[:],
                [style: VaseHeightStyle.internalHeight.parameterString],
                [style: VaseHeightStyle.externalHeight.parameterString],
                [compartments: "1"]]
    }

    static func allCatalogs() throws -> [Catalog] { try allValues().map { try catalog(values: $0) } }

    /// Every parameter by label, from every tab of all the catalogs.
    static func allParameters() throws -> [String: Parameter] {
        var all: [String: Parameter] = [:]
        for catalog in try allCatalogs() {
            for model in catalog.models { for p in model.parameters { all[p.label] = p } }
        }
        return all
    }

    /// The descriptions of the parameters by label, from the raw JSON of the catalogs of
    /// `allValues()` (`CatalogTests.Parameter` does not decode them).
    static func parameterDescriptions() throws -> [String: String] {
        var descriptions: [String: String] = [:]
        for values in try allValues() {
            descriptions.merge(try parameterDescriptions(values: values)) { a, _ in a }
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
    /// Every control the bin tab can list, in order.
    static let bin = printer + ["Grid width", "Grid depth", "Height style", "Height", "Compartments", "Stacking lip",
                                "Pinch", "Tab style", "Funnels", "Scoop", "Front inset", "Base attachment", "Color"]
    /// The default bin's controls: its compartments are too narrow for funnels.
    static let defaultBin = bin.filter { $0 != "Funnels" }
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
        #expect(bin.labels == Self.defaultBin)
        #expect(base.labels == Self.base)
        let compartments = try #require(bin.parameter("Compartments")).key
        #expect(try Self.tabs([compartments: "1"]).bin.labels == Self.bin)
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
            Self.defaultBin.map { $0 == "Height" ? heights : [$0] }.flatMap { $0 }
        }
        let units = try Self.tabs([style: VaseHeightStyle.sevenMillimeterUnits.parameterString])
        #expect(units.bin.labels == Self.defaultBin)
        let inside = try Self.tabs([style: VaseHeightStyle.internalHeight.parameterString])
        #expect(inside.bin.labels == expected(["Internal height", "Snap to 7 mm"]))
        let overall = try Self.tabs([style: VaseHeightStyle.externalHeight.parameterString])
        #expect(overall.bin.labels == expected(["Overall height", "Snap to 7 mm"]))
        for tabs in [units, inside, overall] { #expect(tabs.base.labels == Self.base) }
    }

    @Test func `conditional controls are listed only when they matter`() throws {
        let keys = try Self.keys()
        let tab = try #require(keys["Tab style"]), lip = try #require(keys["Stacking lip"])
        let scoop = try #require(keys["Scoop"]), compartments = try #require(keys["Compartments"])
        func without(_ labels: String...) -> [String] { Self.bin.filter { !labels.contains($0) } }
        // A single compartment is wide enough for funnels with every tab style but None
        let wide = [compartments: "1"]
        for style in VaseTabStyle.allCases where style != .none {
            #expect(try Self.tabs(wide.merging([tab: style.parameterString]) { $1 }).bin.labels == Self.bin, "\(style)")
        }
        let noTabs = try Self.tabs(wide.merging([tab: VaseTabStyle.none.parameterString]) { $1 })
        #expect(noTabs.bin.labels == without("Funnels"))
        let noLip = try Self.tabs(wide.merging([lip: "false"]) { $1 })
        #expect(noLip.bin.labels == without("Pinch"))
        let noScoop = try Self.tabs(wide.merging([scoop: "false"]) { $1 })
        #expect(noScoop.bin.labels == without("Front inset"))
        let bare = try Self.tabs(wide.merging([tab: VaseTabStyle.none.parameterString, lip: "false", scoop: "false"]) { $1 })
        #expect(bare.bin.labels == without("Funnels", "Pinch", "Front inset"))
        // The base tab never lists the bin's controls
        for tabs in [noTabs, noLip, noScoop, bare] { #expect(tabs.base.labels == Self.base) }
    }

    @Test func `tab style and funnels are listed only when the bin can have them`() throws {
        let keys = try Self.keys()
        let units = try #require(keys["Height"]), style = try #require(keys["Height style"])
        let inside = try #require(keys["Internal height"]), overall = try #require(keys["Overall height"])
        let gridX = try #require(keys["Grid width"]), compartments = try #require(keys["Compartments"])
        let lip = try #require(keys["Stacking lip"]), tab = try #require(keys["Tab style"])
        func labels(_ values: [String: String]) throws -> [String] { try Self.tabs(values).bin.labels }
        func lists(_ values: [String: String]) throws -> (tabs: Bool, funnels: Bool) {
            let l = try labels(values)
            return (l.contains("Tab style"), l.contains("Funnels"))
        }
        // The default bin has tabs, but its two compartments are too narrow for funnels
        #expect(try lists([:]) == (true, false))
        // So are two or three compartments in one cell, with every tab style
        for n in ["2", "3"] {
            for s in VaseTabStyle.allCases { #expect(try lists([compartments: n, tab: s.parameterString]) == (true, false), "\(n) \(s)") }
        }
        // Bins of 2 and 3 units have no tabs and so no funnels, even with one wide compartment;
        // 4 units have both
        for height in ["2", "3"] {
            #expect(try lists([units: height]) == (false, false), "\(height)")
            #expect(try lists([units: height, compartments: "1"]) == (false, false), "\(height)")
        }
        #expect(try lists([units: "4", compartments: "1"]) == (true, true))
        // Wide compartments: two in three cells (62.75 mm each) get funnels, six do not (20.9 mm)
        #expect(try lists([gridX: "3", compartments: "2"]) == (true, true))
        #expect(try lists([gridX: "3", compartments: "6"]) == (true, false))
        // Millimeter heights whose tabs would reach below the bed have neither (QV1): an internal
        // height of 12 mm or 15.8 mm, but not 16.8 mm
        let internalStyle = VaseHeightStyle.internalHeight.parameterString
        for (height, expected) in [("12.8", false), ("15.8", false), ("16.8", true)] {
            #expect(try lists([style: internalStyle, inside: height, compartments: "1"]) == (expected, expected), "\(height)")
        }
        // In Overall height the lip is part of the height: 24.8 mm has tabs only without it
        let external = VaseHeightStyle.externalHeight.parameterString
        #expect(try lists([style: external, overall: "24.8", compartments: "1"]) == (false, false))
        #expect(try lists([style: external, overall: "24.8", compartments: "1", lip: "false"]) == (true, true))
        // The page lists them exactly when the geometry has them
        for values in [[units: "3"], [units: "4"], [style: internalStyle, inside: "15.8"], [style: internalStyle, inside: "16.8"],
                       [style: external, overall: "24.8"], [style: external, overall: "24.8", lip: "false"]] {
            for n in [1, 2] {
                var input = VaseInput.defaults
                input.compartments = n
                switch values[style] {
                case internalStyle?: input.heightStyle = .internalHeight; input.internalHeight = Double(values[inside]!)!
                case external?: input.heightStyle = .externalHeight; input.externalHeight = Double(values[overall]!)!
                default: input.unitsHeight = Double(values[units]!)!
                }
                input.lip = values[lip] != "false"
                let g = VaseGeometry(input.configuration)
                let listed = try lists(values.merging([compartments: String(n)]) { $1 })
                #expect(listed == (g.tabsPossible, g.funnelsPossible), "\(values) \(n)")
            }
        }
    }

    /// The triangles of a 3MF model XML by their vertex coordinates, each starting at its least
    /// vertex: the mesh without the order of its vertices and triangles, which varies between runs.
    static func triangles(_ xml: String) -> Set<[String]> {
        let vertices = xml.matches(of: /<vertex x="([^"]+)" y="([^"]+)" z="([^"]+)"/).map { "\($0.1) \($0.2) \($0.3)" }
        var set: Set<[String]> = []
        for m in xml.matches(of: /<triangle v1="(\d+)" v2="(\d+)" v3="(\d+)"/) {
            let v = [m.1, m.2, m.3].map { vertices[Int($0)!] }
            set.insert([[v[0], v[1], v[2]], [v[1], v[2], v[0]], [v[2], v[0], v[1]]].min { $0.lexicographicallyPrecedes($1) }!)
        }
        return set
    }

    @Test func `controls that are not listed do not change the download`() throws {
        let keys = try Self.keys()
        let units = try #require(keys["Height"]), tab = try #require(keys["Tab style"])
        let funnel = try #require(keys["Funnels"]), compartments = try #require(keys["Compartments"])
        func mesh(_ values: [String: String]) throws -> Set<[String]> { Self.triangles(try Self.download("Vase bin", values).xml) }
        // A bin of 3 units has no tabs: its tab style and funnels are not listed and not used
        let short = [units: "3", compartments: "1"]
        let plain = try mesh(short)
        #expect(try mesh(short.merging([tab: VaseTabStyle.broken.parameterString, funnel: "false"]) { $1 }) == plain)
        // The default bin's compartments are too narrow for funnels
        let base = try mesh([:])
        #expect(!base.isEmpty)
        #expect(try mesh([funnel: "false"]) == base)
        // Listed controls do change it: the tab style of the default bin, the funnels of one compartment
        #expect(try mesh([tab: VaseTabStyle.none.parameterString]) != base)
        #expect(try mesh([compartments: "1", funnel: "false"]) != (try mesh([compartments: "1"])))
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

    @Test func `the bottom layers description states the floor limit`() throws {
        let description = try #require(Self.parameterDescriptions()["Bottom layers"])
        #expect(description.contains("The floor is at most 5 mm thick, so thick layers allow fewer: layer height 0.6 mm allows 8."))
    }

    @Test func `the bottom layers follow the floor limit`() throws {
        let keys = try Self.keys()
        let line = try #require(keys["Line width"]), layer = try #require(keys["Layer height"])
        let bottom = try #require(keys["Bottom layers"])
        // The description reports the bottom layers the parts get
        let thick = try Self.catalog(values: [line: "0.6", layer: "0.6", bottom: "10"])
        #expect(thick.description?.contains("layer height 0.6 mm, 8 bottom layers, no top layers") == true)
        let (lo, hi, _) = try Self.download("Vase base", [line: "0.6", layer: "0.6", bottom: "10"])
        #expect(abs(lo[2]) < 1e-6 && abs(hi[2] - (5 + 8 * 0.6)) < 1e-6, "\(lo[2]) to \(hi[2])")
    }

    @Test func `the compartments description states the limits`() throws {
        let description = try #require(Self.parameterDescriptions()["Compartments"])
        #expect(description.contains("at most \(VaseLimits.compartmentsPerCell) per grid cell"))
        #expect(description.contains("at most \(VaseLimits.maxSlabs) such blocks"))
        // The example is the tallest, widest bin at the thinnest layer: 4 compartments
        var input = VaseInput.defaults
        input.gridX = VaseLimits.gridSize.upperBound
        input.unitsHeight = VaseLimits.unitsHeight.upperBound
        input.layer = VaseLimits.layer.lowerBound
        input.compartments = VaseLimits.compartments.upperBound
        #expect(input.configuration.compartments == 4)
        #expect(description.contains("tall bins with thin layers allow fewer compartments: 12 units at layer 0.1 mm allows 4."))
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
