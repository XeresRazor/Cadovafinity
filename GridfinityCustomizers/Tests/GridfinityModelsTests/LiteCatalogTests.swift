import Testing
import Foundation
@_spi(ParameterInternals) import Cadova
@testable import GridfinityModels

/// Checks the lite bin customizer's parameter catalog and the default build of the real
/// `gridfinity-lite` executable, as `CatalogTests` does for the baseplate (see there for the
/// request format). These tests run the debug executable `.build/debug/gridfinity-lite`; build it
/// first (`swift build`).
@Suite struct LiteCatalogTests {
    typealias Catalog = CatalogTests.Catalog
    typealias Model = CatalogTests.Model
    typealias Parameter = CatalogTests.Parameter
    typealias Option = CatalogTests.Option
    typealias JSONValue = CatalogTests.JSONValue

    enum CatalogError: Error, CustomStringConvertible {
        case failed(Int32), missing
        var description: String {
            switch self {
            case .failed(let status): "gridfinity-lite exited with status \(status)"
            case .missing: "gridfinity-lite has not been built; run `swift build` before `swift test`"
            }
        }
    }

    static let executable = CatalogTests.packageRoot.appending(path: ".build/debug/gridfinity-lite")

    static func temporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "gridfinity-lite-\(UUID().uuidString)", directoryHint: .isDirectory)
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

    /// The single model of a catalog.
    static func bin(_ values: [String: String] = [:]) throws -> Model {
        let catalog = try catalog(values: values)
        try #require(catalog.models.count == 1)
        return catalog.models[0]
    }

    /// The catalogs that together list every parameter: the default one (7 mm units, no holes),
    /// one for each millimeter height style, and one with magnet holes.
    static func allCatalogs() throws -> [Model] {
        let first = try bin()
        let heightStyle = try #require(first.parameter("Height style")).key
        let holes = try #require(first.parameter("Holes")).key
        return [first,
                try bin([heightStyle: BinHeightStyle.internalHeight.parameterString]),
                try bin([heightStyle: BinHeightStyle.externalHeight.parameterString]),
                try bin([holes: LiteHoleStyle.magnet.parameterString])]
    }

    /// The parameter keys by label, from all the catalogs.
    static func keys() throws -> [String: String] {
        let pairs = try allCatalogs().flatMap { $0.parameters.map { ($0.label, $0.key) } }
        return Dictionary(pairs) { a, _ in a }
    }

    static let base = ["Grid width", "Grid depth", "Height style", "Height", "Lip style",
                       "Compartments X", "Compartments Y", "Tab style"]
    static let tail = ["Holes", "Base division X", "Base division Y", "Bottom thickness", "Color"]

    @Test func `one model with the page metadata and the credits`() throws {
        let catalog = try Self.catalog()
        #expect(catalog.models.map(\.name) == ["Lite bin"])
        #expect(catalog.title == "Gridfinity Lite Bin")
        #expect(catalog.author == "David Green (port)")
        #expect(catalog.license == "MIT")
        let description = try #require(catalog.description)
        #expect(description.contains("Original Gridfinity system by Zachary Freedman and Voidstar Lab LLC. Lite bin design from gridfinity-rebuilt-openscad by Kenneth Hodson. This is a port to Swift and Cadova."))
        #expect(description.contains("Bin: 3 x 3 cells, 125.5 x 125.5 x 45.55 mm"))
        #expect(description.contains("takes longer to build"))
        #expect(!description.contains("\u{2014}"))
        for model in try Self.allCatalogs() {
            for p in model.parameters {
                #expect(p.label.contains("\u{2014}") == false)
            }
        }
        // The single model's page shows the model's metadata, which it takes from the project
        let model = try #require(catalog.models.first)
        #expect(model.title == "Gridfinity Lite Bin")
        #expect(model.description == description)
    }

    @Test func `the description reports the bin the parameters give`() throws {
        let keys = try Self.keys()
        let small = try Self.catalog(values: [try #require(keys["Grid width"]): "1.5",
                                              try #require(keys["Height"]): "3"])
        #expect(small.description?.contains("Bin: 1.5 x 3 cells, 62.5 x 125.5 x 24.55 mm") == true)
    }

    @Test func `the default controls, one declaration each`() throws {
        let keys = try Self.keys()
        let model = try Self.bin()
        #expect(model.labels == Self.base + Self.tail)
        for p in model.parameters { #expect(p.key == keys[p.label], "\(p.label)") }
    }

    @Test func `tab style disappears when the bin is too short for tabs`() throws {
        let keys = try Self.keys()
        let height = try #require(keys["Height"])
        let short = try Self.bin([height: "2"])
        #expect(short.labels == Self.base.filter { $0 != "Tab style" } + Self.tail)
        let tall = try Self.bin([height: "3"])
        #expect(tall.labels == Self.base + Self.tail)
    }

    @Test func `the controls follow the height style`() throws {
        let keys = try Self.keys()
        let style = try #require(keys["Height style"])
        func expected(_ heights: [String]) -> [String] {
            ["Grid width", "Grid depth", "Height style"] + heights
                + ["Lip style", "Compartments X", "Compartments Y", "Tab style"] + Self.tail
        }
        let units = try Self.bin([style: BinHeightStyle.sevenMillimeterUnits.parameterString])
        #expect(units.labels == expected(["Height"]))
        let inside = try Self.bin([style: BinHeightStyle.internalHeight.parameterString])
        #expect(inside.labels == expected(["Internal height", "Snap to 7 mm"]))
        let overall = try Self.bin([style: BinHeightStyle.externalHeight.parameterString])
        #expect(overall.labels == expected(["Overall height", "Snap to 7 mm"]))
        // The two millimeter styles share one Snap to 7 mm
        #expect(inside.parameter("Snap to 7 mm")?.key == overall.parameter("Snap to 7 mm")?.key)
    }

    @Test(arguments: LiteHoleStyle.allCases)
    func `only corners follows the hole style`(_ style: LiteHoleStyle) throws {
        let keys = try Self.keys()
        let model = try Self.bin([try #require(keys["Holes"]): style.parameterString])
        let offered: Bool
        switch style {
        case .magnet, .magnetAndScrew, .magnetAndScrewSlit: offered = true
        case .none: offered = false
        }
        let tail = offered ? ["Holes", "Only corners"] + Self.tail.dropFirst() : Self.tail
        #expect(model.labels == Self.base + tail, "\(style)")
    }

    @Test func `choices list the options in order with their display names`() throws {
        var all: [String: Parameter] = [:]
        for model in try Self.allCatalogs() { for p in model.parameters { all[p.label] = p } }
        func options(_ label: String) -> [Option]? { all[label]?.options }
        func numbered(_ labels: [String]) -> [Option] {
            labels.enumerated().map { Option(label: $1, value: String($0)) }
        }
        #expect(options("Height style") == [Option(label: "7 mm units", value: "sevenMillimeterUnits"),
                                            Option(label: "Internal height", value: "internalHeight"),
                                            Option(label: "Overall height", value: "externalHeight")])
        #expect(options("Lip style") == numbered(["Regular lip", "No lip", "No lip (same height)"]))
        #expect(options("Tab style") == numbered(["Full", "Auto", "Left", "Center", "Right", "None"]))
        // No refined holes (Q9)
        #expect(options("Holes") == numbered(["None", "Magnet", "Magnet and screw",
                                              "Magnet and screw (printable slit)"]))
        // The base division stops at LiteLimits.baseDivision
        let divisions = numbered(["Auto", "1"])
        #expect(options("Base division X") == divisions)
        #expect(options("Base division Y") == divisions)
        #expect(divisions.last?.value == String(LiteLimits.baseDivision.rawValue))
        for (label, p) in all {
            #expect((p.type == "choice") == (p.options != nil), "\(label)")
        }
    }

    @Test func `defaults, ranges, steps, units and types come from the model library`() throws {
        var all: [String: Parameter] = [:]
        for model in try Self.allCatalogs() { for p in model.parameters { all[p.label] = p } }
        #expect(all.count == 17)
        let d = LiteInput.defaults
        func value(_ label: String) -> JSONValue? { all[label]?.default }
        #expect(value("Grid width") == .number(d.gridX))
        #expect(value("Grid depth") == .number(d.gridY))
        #expect(value("Height style") == .string(d.heightStyle.parameterString))
        #expect(value("Height") == .number(d.unitsHeight))
        #expect(value("Internal height") == .number(d.internalHeight))
        #expect(value("Overall height") == .number(d.externalHeight))
        #expect(value("Snap to 7 mm") == .bool(d.snapHeight))
        #expect(value("Lip style") == .string(d.lipStyle.parameterString))
        #expect(value("Compartments X") == .number(Double(d.compartmentsX)))
        #expect(value("Compartments Y") == .number(Double(d.compartmentsY)))
        #expect(value("Tab style") == .string(d.tabStyle.parameterString))
        #expect(value("Holes") == .string(d.holeStyle.parameterString))
        #expect(value("Only corners") == .bool(d.onlyCorners))
        #expect(value("Base division X") == .string(d.baseDivisionX.parameterString))
        #expect(value("Base division Y") == .string(d.baseDivisionY.parameterString))
        #expect(value("Bottom thickness") == .number(d.bottomThickness))
        #expect(value("Color") == .string(d.color.parameterString))
        #expect(d.color.parameterString == "#ff6347")

        func range(_ label: String) -> ClosedRange<Double>? {
            guard let p = all[label], let lo = p.minimum, let hi = p.maximum else { return nil }
            return lo...hi
        }
        func doubles(_ r: ClosedRange<Int>) -> ClosedRange<Double> { Double(r.lowerBound)...Double(r.upperBound) }
        let ranges: [String: ClosedRange<Double>] = [
            "Grid width": LiteLimits.gridSize, "Grid depth": LiteLimits.gridSize,
            "Height": LiteLimits.unitsHeight, "Internal height": LiteLimits.internalHeight,
            "Overall height": LiteLimits.externalHeight,
            "Compartments X": doubles(LiteLimits.compartments), "Compartments Y": doubles(LiteLimits.compartments),
            "Bottom thickness": LiteLimits.bottomThickness,
        ]
        for (label, p) in all {
            #expect(range(label) == ranges[label], "\(label)")
            if ranges[label] == nil { #expect(p.minimum == nil && p.maximum == nil, "\(label)") }
        }

        let steps: [String: Double] = ["Grid width": LiteLimits.gridStep, "Grid depth": LiteLimits.gridStep,
                                       "Height": 1, "Internal height": 1, "Overall height": 1,
                                       "Bottom thickness": LiteLimits.bottomThicknessStep]
        for (label, p) in all { #expect(p.step == steps[label], "\(label)") }

        let units = ["Grid width": "cells", "Grid depth": "cells", "Height": "units",
                     "Internal height": "mm", "Overall height": "mm",
                     "Compartments X": "compartments", "Compartments Y": "compartments",
                     "Bottom thickness": "mm"]
        for (label, p) in all { #expect(p.unit == units[label], "\(label)") }

        let types = ["Height style": "choice", "Lip style": "choice", "Tab style": "choice", "Holes": "choice",
                     "Base division X": "choice", "Base division Y": "choice",
                     "Compartments X": "integer", "Compartments Y": "integer",
                     "Snap to 7 mm": "boolean", "Only corners": "boolean", "Color": "color"]
        for (label, p) in all { #expect(p.type == (types[label] ?? "number"), "\(label)") }
    }

    @Test func `the download sits on the bed`() throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try Self.run(["model": "Lite bin", "output": directory.path, "values": [String: String]()], in: directory)
        let (lo, hi, xml) = try CatalogTests.meshBounds(of: directory.appending(path: "Lite bin.3mf"))

        let design = LiteDesign(LiteInput.defaults.configuration)
        #expect(abs(lo[2]) < 1e-6)
        // The top of the lip is a rounded edge, so its highest vertex sits just under the lip's
        // nominal top (45.548), as in the standard bin
        #expect(hi[2] <= design.topHeight + 1e-6 && hi[2] > design.topHeight - 1e-3)
        // The wall is 0.005 mm wider than `gx * l_grid - 0.5` (125.505 for the default bin, as in
        // the OpenSCAD bounds of lite_default); `width` and `depth` are the nominal sizes.
        #expect(abs((hi[0] - lo[0]) - (design.width + 0.005)) < 1e-6)
        #expect(abs((hi[1] - lo[1]) - (design.depth + 0.005)) < 1e-6)
        // Centered on the origin in X and Y
        #expect(abs(hi[0] + lo[0]) < 1e-6 && abs(hi[1] + lo[1]) < 1e-6)
        #expect(xml.contains(#"name="Lite bin""#))
        #expect(xml.contains(##"color="#ff6347""##))
    }
}
