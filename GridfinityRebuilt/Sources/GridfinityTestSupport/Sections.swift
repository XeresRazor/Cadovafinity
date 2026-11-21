import Foundation
import Testing
import Cadova

/// A straight probe line in a horizontal cross-section: along X at y = `at` (`axis` "x") or
/// along Y at x = `at` (`axis` "y"), from `from` to `to`. `length` is how much of the line lies
/// inside the section; nil in a probe that has not been measured.
public struct SectionProbe: Sendable, Codable, Equatable {
    public var axis: String
    public var at: Double
    public var from: Double
    public var to: Double
    public var length: Double?

    public init(axis: String, at: Double, from: Double, to: Double, length: Double? = nil) {
        self.axis = axis; self.at = at; self.from = from; self.to = to; self.length = length
    }
}

/// A horizontal cross-section at height `z` (named apart from Cadova's `Section`, the loft
/// section type): its area in mm^2, its number of closed loops
/// (outer boundaries and holes), and its probes.
public struct LayerSection: Sendable, Codable {
    public var z: Double
    public var area: Double
    public var loops: Int
    public var probes: [SectionProbe]

    public init(z: Double, area: Double, loops: Int, probes: [SectionProbe]) {
        self.z = z; self.area = area; self.loops = loops; self.probes = probes
    }
}

/// The width in mm of the band that stands in for a probe line. It is narrower than the
/// 0.001 mm magic slices the probes must see through.
public let sectionProbeWidth = 2e-4

/// Slices `geometry` at height `z` and measures the section and its probes. `segments` is the
/// segment count per full circle and must equal FN in Reference/generate.py.
public func measureSection(
    _ geometry: any Geometry3D, atZ z: Double, probes: [SectionProbe] = [], segments: Int = 64
) async throws -> LayerSection {
    let slice = geometry.withSegmentation(count: segments).sliced(atZ: z)
    return try await ModelFileGenerator.evaluate { evaluator in
        let whole = await evaluator.measurements(of: slice)
        var measured: [SectionProbe] = []
        for probe in probes {
            let w = sectionProbeWidth
            let band: any Geometry2D = probe.axis == "x"
                ? Rectangle([probe.to - probe.from, w]).translated(x: probe.from, y: probe.at - w / 2)
                : Rectangle([w, probe.to - probe.from]).translated(x: probe.at - w / 2, y: probe.from)
            let inside = await evaluator.measurements(of: slice.intersecting { band }).area
            var p = probe
            p.length = inside / w
            measured.append(p)
        }
        return LayerSection(z: z, area: await whole.area, loops: whole.contourCount, probes: measured)
    }
}

extension ReferenceSet {
    private struct RawSections: Decodable { var sections: [LayerSection]? }

    /// The cross-sections Reference/generate.py recorded for a case.
    public func sections(_ name: String) throws -> [LayerSection] {
        let url = packageDirectory.appendingPathComponent("Reference/reference.json")
        let all = try JSONDecoder().decode([String: RawSections].self, from: Data(contentsOf: url))
        guard let entry = all[name] else { throw ReferenceError.missing(name) }
        guard let sections = entry.sections, !sections.isEmpty else { throw ReferenceError.noSections(name) }
        return sections
    }
}

/// Compares the cross-sections of `geometry` with those recorded for the named case: the area
/// (relative `areaTolerance`, at least `areaFloor` mm^2), the loop count (exact) and every
/// probe's inside length (`probeTolerance` mm).
///
/// When `references` is nil, the reference set is resolved from the caller's file, as in
/// `expectMatchesReference`.
public func expectSectionsMatchReference(
    _ name: String, _ geometry: any Geometry3D,
    references: ReferenceSet? = nil,
    areaTolerance: Double = 1e-5, areaFloor: Double = 1e-4, probeTolerance: Double = 1e-3,
    segments: Int = 64,
    sourceLocation: SourceLocation = #_sourceLocation
) async throws {
    let references = references ?? ReferenceSet.containing(file: sourceLocation.filePath)
    for expected in try references.sections(name) {
        let unmeasured = expected.probes.map { p in var q = p; q.length = nil; return q }
        let actual = try await measureSection(geometry, atZ: expected.z, probes: unmeasured, segments: segments)
        let limit = max(areaTolerance * expected.area, areaFloor)
        if abs(actual.area - expected.area) > limit {
            Issue.record(Comment(rawValue: "\(name) z \(expected.z): area \(actual.area) vs reference \(expected.area) (allowed \(limit))"), sourceLocation: sourceLocation)
        }
        if actual.loops != expected.loops {
            Issue.record(Comment(rawValue: "\(name) z \(expected.z): \(actual.loops) loops vs reference \(expected.loops)"), sourceLocation: sourceLocation)
        }
        for (a, e) in zip(actual.probes, expected.probes) {
            guard let al = a.length, let el = e.length, abs(al - el) <= probeTolerance else {
                Issue.record(Comment(rawValue: "\(name) z \(expected.z): probe \(e.axis) = \(e.at) from \(e.from) to \(e.to): \(String(describing: a.length)) vs reference \(String(describing: e.length))"), sourceLocation: sourceLocation)
                continue
            }
        }
    }
}
