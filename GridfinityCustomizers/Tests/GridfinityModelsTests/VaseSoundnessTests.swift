import Testing
import Cadova
import GridfinityRebuilt
@testable import GridfinityModels

/// The vase invariants on built geometry, at the corners of the ranges. The configurations are
/// validated, as the page validates them, and built with the page's segmentation.
///
/// - Each part is one solid: one connected component of positive volume. The others, if any,
///   are sealed cavities (negative volume: the hollow under the scoop ramp) or zero-volume
///   leftovers of coplanar cuts (a base with a 4.8 mm floor has three); neither is material.
/// - Its lowest point is on the bed.
/// - Every layer of the bin has one outer outline, the one the slicer's spiral traces (outlines
///   inside a hole are not counted). The exception is the original's: above the last divider
///   slab, below `height`, each divider stands free, so those layers have one outline per
///   compartment. OpenSCAD's own mesh has the same outlines (checked on the default bin and on
///   2 units).
/// - Above the base's foot there is nothing but the X cross, the floor at most `maxFloor` thick.
///   The foot itself is not counted by outlines: at line width 0.25 its ribs and magnet bosses
///   meet the shell in points, and OpenSCAD's mesh has several outlines there too.
struct VaseSoundnessTests {
    static func configuration(_ change: (inout VaseConfiguration) -> Void) -> VaseConfiguration {
        var c = VaseConfiguration()
        change(&c)
        return c.validated()
    }

    /// Bins at the corners of the ranges and with every feature on and off.
    static let bins: [(String, VaseConfiguration)] = [
        ("default", configuration { _ in }),
        ("2x1, 3 compartments, broken", configuration { $0.gridX = 2; $0.compartments = 3; $0.tabStyle = .broken }),
        ("3x1, 2 compartments, auto, funnels", configuration { $0.gridX = 3; $0.compartments = 2; $0.tabStyle = .auto }),
        ("3x1, 2 compartments, left", configuration { $0.gridX = 3; $0.compartments = 2; $0.tabStyle = .left }),
        ("3x1, 2 compartments, right, line 0.25, layer 0.1",
         configuration { $0.gridX = 3; $0.compartments = 2; $0.tabStyle = .right; $0.nozzle = 0.25; $0.layer = 0.1 }),
        ("2x2, 2 compartments, center", configuration { $0.gridX = 2; $0.gridY = 2; $0.compartments = 2; $0.tabStyle = .center }),
        ("1x1, 1 compartment, funnel", configuration { $0.compartments = 1 }),
        ("6x1, 1 compartment, 6 funnels", configuration { $0.gridX = 6; $0.compartments = 1 }),
        ("1x3, 2 compartments", configuration { $0.gridY = 3 }),
        ("no scoop", configuration { $0.scoop = false; $0.inset = false }),
        ("no lip", configuration { $0.lip = false; $0.pinch = false }),
        ("no lip, no scoop", configuration { $0.lip = false; $0.pinch = false; $0.scoop = false; $0.inset = false }),
        ("no bottom layers", configuration { $0.bottomLayers = 0 }),
        ("no bottom layers, line 0.25, layer 0.1", configuration { $0.bottomLayers = 0; $0.nozzle = 0.25; $0.layer = 0.1 }),
        ("2 units", configuration { $0.gridZ = 2 }),
        ("4 units, layer 0.6, 10 bottom layers", configuration { $0.gridZ = 4; $0.layer = 0.6; $0.bottomLayers = 10 }),
        ("internal 16.1 mm (the bed gate's threshold), layer 0.6, 10 bottom layers",
         configuration { $0.heightMode = .internalMillimeters; $0.gridZ = 16.1; $0.layer = 0.6; $0.bottomLayers = 10 }),
        ("1x1, 3 compartments, broken, line 1.0, layer 0.6",
         configuration { $0.compartments = 3; $0.tabStyle = .broken; $0.nozzle = 1; $0.layer = 0.6 }),
        ("2x1, 4 compartments, line 1.0, layer 0.6, 10 bottom layers",
         configuration { $0.gridX = 2; $0.compartments = 4; $0.nozzle = 1; $0.layer = 0.6; $0.bottomLayers = 10 }),
        ("1x1, 3 compartments, line 0.25, layer 0.1", configuration { $0.compartments = 3; $0.nozzle = 0.25; $0.layer = 0.1 }),
        ("overall 87.8 mm, no lip, snap (86 mm tall)",
         configuration { $0.heightMode = .externalMillimeters; $0.gridZ = 87.8; $0.lip = false; $0.pinch = false; $0.snapHeight = true }),
    ]

    /// Bases at the thickest floors the limits allow, the thinnest and thickest lines, and with
    /// the magnet holes and the cross off.
    static let bases: [(String, VaseConfiguration)] = [
        ("default", configuration { _ in }),
        ("layer 0.6, 10 bottom layers requested (8 built)", configuration { $0.layer = 0.6; $0.bottomLayers = 10 }),
        ("layer 0.55, 10 bottom layers requested (9 built)", configuration { $0.layer = 0.55; $0.bottomLayers = 10 }),
        ("layer 0.5, 10 bottom layers (a 5 mm floor)", configuration { $0.nozzle = 0.5; $0.layer = 0.5; $0.bottomLayers = 10 }),
        ("line 1.0, layer 0.6, 10 bottom layers requested", configuration { $0.nozzle = 1; $0.layer = 0.6; $0.bottomLayers = 10 }),
        ("line 0.25, layer 0.1, no bottom layers", configuration { $0.nozzle = 0.25; $0.layer = 0.1; $0.bottomLayers = 0 }),
        ("layer 0.6, 10 bottom layers requested, no magnets, no cross",
         configuration { $0.layer = 0.6; $0.bottomLayers = 10; $0.magnetHoles = false; $0.baseStyle = .none }),
    ]

    /// At most this many layers are sampled per part, evenly spread.
    static let maxSamples = 150

    /// The layer midpoints from 0 up to `top`, every layer or spread out to `maxSamples`.
    static func layerMidpoints(layer: Double, top: Double) -> [Double] {
        let count = Int((top / layer).rounded(.up))
        let stride = max(1, (count + maxSamples - 1) / maxSamples)
        return Swift.stride(from: 0, to: count, by: stride).map { (Double($0) + 0.5) * layer }.filter { $0 < top }
    }

    /// The volumes of a part's solids: its connected components of positive volume (more than
    /// 1e-6 mm^3, so zero-volume leftovers do not count).
    static func solids(_ g: any Geometry3D, _ e: GeometryEvaluator) async -> [Double] {
        var volumes: [Double] = []
        for part in await e.components(of: g) { volumes.append(await e.measurements(of: part).volume) }
        return volumes.filter { $0 > 1e-6 }
    }

    @Test(arguments: bins)
    func `the bin is one solid on the bed with one outer outline per layer`(_ label: String, _ c: VaseConfiguration) async throws {
        let design = VaseDesign(c), g = design.geometry
        let bin = design.placedBin()
        // The top of the last divider slab, placed; above it the dividers stand free
        let slabTop = (g.slabIndices.last.map { g.dBottom + Double($0 + 1) * c.layer } ?? 0) - design.binFloorZ
        let (solids, bounds, outlines) = try await ModelFileGenerator.evaluate { e in
            let bounds = await e.bounds(of: bin)
            var outlines: [(Double, Int)] = []
            for z in Self.layerMidpoints(layer: c.layer, top: bounds?.maximum.z ?? 0) {
                outlines.append((z, await e.components(of: bin.sliced(atZ: z).fillingHoles()).count))
            }
            return (await Self.solids(bin, e), bounds, outlines)
        }
        #expect(solids.count == 1, "\(label): solids \(solids)")
        let lowest = try #require(bounds).minimum.z
        #expect(abs(lowest) <= 1e-9, "\(label): lowest point \(lowest)")
        #expect(!outlines.isEmpty, "\(label)")
        for (z, n) in outlines where n != 1 {
            let freeDividers = c.compartments > 1 && z > slabTop && z < g.height - design.binFloorZ && n == c.compartments
            if !freeDividers { Issue.record("\(label): \(n) outer outlines at z = \(z)") }
        }
    }

    @Test(arguments: bases)
    func `the base is one solid on the bed with only the cross above its foot`(_ label: String, _ c: VaseConfiguration) async throws {
        let design = VaseDesign(c), g = design.geometry, foot = g.d.hBase
        let base = design.placedBase()
        let cross = g.profileX(0.1)
        let top = foot + (c.baseStyle == .none ? 0 : g.dBottom)
        let above = c.baseStyle == .none ? [] : Self.layerMidpoints(layer: c.layer, top: g.dBottom).map { foot + $0 }
        let r = try await ModelFileGenerator.evaluate { e in
            // Above the foot: the section and what of it lies outside the cross
            var sections: [(z: Double, area: Double, outside: Double, outlines: Int)] = []
            for z in above + [foot + 0.5 * (top - foot), top - 1e-3] where z > foot {
                let s = base.sliced(atZ: z)
                sections.append((z, await e.measurements(of: s).area, await e.measurements(of: s.subtracting { cross }).area,
                                 await e.components(of: s.fillingHoles()).count))
            }
            let nothing = await e.measurements(of: base.sliced(atZ: top + 0.01)).area
            return (await Self.solids(base, e), await e.bounds(of: base), sections, await e.measurements(of: cross).area, nothing)
        }
        #expect(r.0.count == 1, "\(label): solids \(r.0)")
        let bounds = try #require(r.1)
        #expect(abs(bounds.minimum.z) <= 1e-9, "\(label): lowest point \(bounds.minimum.z)")
        #expect(abs(bounds.maximum.z - top) <= 1e-9, "\(label): top \(bounds.maximum.z) vs \(top)")
        #expect(above.isEmpty == (c.baseStyle == .none), "\(label)")
        for s in r.2 {
            #expect(abs(s.area - r.3) <= 1e-6 * r.3, "\(label) z \(s.z): section \(s.area) vs cross \(r.3)")
            #expect(s.outside <= 1e-6, "\(label) z \(s.z): \(s.outside) mm^2 outside the cross")
            #expect(s.outlines == 1, "\(label) z \(s.z): \(s.outlines) outlines")
        }
        #expect(r.4 == 0, "\(label): material above the top")
    }
}
