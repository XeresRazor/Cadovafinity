import Foundation
import GridfinityRebuilt
import GridfinityTestSupport
@testable import GridfinityModels

/// Configurations of the vase reference cases, built from the defines Reference/generate.py
/// recorded in reference.json (and derived.json).
enum VaseReference {
    static let refs = ReferenceSet.containing()

    struct BadDefine: Error, CustomStringConvertible {
        let text: String
        var description: String { "cannot apply the define \(text) to VaseConfiguration" }
    }

    /// The recorded defines of a reference case, without `case=`.
    static func defines(_ name: String) throws -> [String] {
        let url = refs.packageDirectory.appendingPathComponent("Reference/reference.json")
        let all = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        guard let entry = all?[name] as? [String: Any], let defines = entry["defines"] as? [String] else {
            throw ReferenceError.missing(name)
        }
        return defines.filter { !$0.hasPrefix("case=") }
    }

    /// The configuration of a case. `original` reproduces the unpatched OpenSCAD file
    /// (`keepTabsAboveBed = false`); the patched cases of Task 13 use `original: false`.
    static func configuration(_ name: String, original: Bool = true) throws -> VaseConfiguration {
        var c = VaseConfiguration()
        c.keepTabsAboveBed = !original
        for define in try defines(name) { try apply(define, to: &c) }
        return c
    }

    static func apply(_ define: String, to c: inout VaseConfiguration) throws {
        let parts = define.split(separator: "=", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { throw BadDefine(text: define) }
        let value = parts[1]
        func double() throws -> Double { guard let v = Double(value) else { throw BadDefine(text: define) }; return v }
        func int() throws -> Int { guard let v = Int(value) else { throw BadDefine(text: define) }; return v }
        func bool() throws -> Bool {
            guard value == "true" || value == "false" else { throw BadDefine(text: define) }
            return value == "true"
        }
        switch parts[0] {
        case "nozzle": c.nozzle = try double()
        case "layer": c.layer = try double()
        case "bottom_layer": c.bottomLayers = try int()
        case "gridx": c.gridX = try int()
        case "gridy": c.gridY = try int()
        case "gridz": c.gridZ = try double()
        case "n_divx": c.compartments = try int()
        case "enable_holes": c.magnetHoles = try bool()
        case "enable_zsnap": c.snapHeight = try bool()
        case "enable_lip": c.lip = try bool()
        case "enable_scoop_chamfer": c.scoop = try bool()
        case "enable_funnel": c.funnel = try bool()
        case "enable_inset": c.inset = try bool()
        case "enable_pinch": c.pinch = try bool()
        case "gridz_define":
            guard let mode = HeightMode(rawValue: try int()) else { throw BadDefine(text: define) }
            c.heightMode = mode
        case "style_tab":
            guard let style = VaseTabStyle(rawValue: try int()) else { throw BadDefine(text: define) }
            c.tabStyle = style
        case "style_base":
            guard let style = VaseBaseStyle(rawValue: try int()) else { throw BadDefine(text: define) }
            c.baseStyle = style
        case "a_tab": c.tabAngle = try double()
        case "type": break   // the test chooses the bin or the base
        case "$fn": break    // the test passes the segment count to expectMatchesReference
        default: throw BadDefine(text: define)
        }
    }
}
