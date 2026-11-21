import Cadova
import Foundation

// File-private, so they cannot clash with any Cadova vector function of the same name.
fileprivate func dot(_ a: Vector3D, _ b: Vector3D) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
fileprivate func cross(_ a: Vector3D, _ b: Vector3D) -> Vector3D {
    Vector3D(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

/// Sine and cosine of an angle in degrees, exact at multiples of 90 degrees, as OpenSCAD's
/// `sin_degrees` and `cos_degrees` are (libm's `cos(3 * pi / 2)` is about -1.8e-16, not 0). Faces
/// of a Minkowski sum that are coplanar in OpenSCAD's model are then exactly coplanar here too.
fileprivate func sinDegrees(_ degrees: Double) -> Double {
    var x = degrees.truncatingRemainder(dividingBy: 360)
    if x < 0 { x += 360 }
    switch x {
    case 0, 180: return 0
    case 90: return 1
    case 270: return -1
    default: return sin(x * Double.pi / 180)
    }
}

fileprivate func cosDegrees(_ degrees: Double) -> Double { sinDegrees(degrees + 90) }

/// The closed half-space `normal · p <= offset`. The normal has length 1.
public struct HalfSpace: Sendable, Hashable {
    public var normal: Vector3D
    public var offset: Double

    public init(normal: Vector3D, offset: Double) {
        let length = dot(normal, normal).squareRoot()
        self.normal = Vector3D(normal.x / length, normal.y / length, normal.z / length)
        self.offset = offset / length
    }

    /// The other closed side, `normal · p >= offset`.
    public var flipped: HalfSpace { HalfSpace(normal: Vector3D(-normal.x, -normal.y, -normal.z), offset: -offset) }
}

/// The closed half-plane `normal · p <= offset` in 2D.
public struct HalfPlane: Sendable, Hashable {
    public var normal: Vector2D
    public var offset: Double
    public init(normal: Vector2D, offset: Double) { self.normal = normal; self.offset = offset }
    func value(_ p: Vector2D) -> Double { normal.x * p.x + normal.y * p.y - offset }
}

/// A bounded convex polytope: the intersection of `halfSpaces`, with its vertices.
///
/// The cutters are unions of these, so that their Minkowski sum with a sphere is exact (see
/// `minkowskiSum`). Differences are decomposed: `P - Q` for convex `Q` is the union, over the
/// planes of `Q`, of the part of `P` on each plane's outer side. The pieces overlap, which a
/// union does not mind.
public struct ConvexPolytope: Sendable {
    public let halfSpaces: [HalfSpace]
    public let vertices: [Vector3D]

    static let tolerance = 1e-9

    /// The polytope of `halfSpaces`, with its vertices found from every triple of planes.
    public init(_ halfSpaces: [HalfSpace]) {
        self.init(halfSpaces: halfSpaces, vertices: Self.enumerateVertices(halfSpaces))
    }

    init(halfSpaces: [HalfSpace], vertices: [Vector3D]) {
        self.halfSpaces = halfSpaces
        self.vertices = vertices
    }

    /// True when the polytope has no interior: under four vertices, or every vertex on one of its
    /// own planes (a flat intersection always lies on one of its defining planes).
    public var isDegenerate: Bool {
        guard vertices.count >= 4 else { return true }
        return halfSpaces.contains { h in vertices.allSatisfy { abs(dot(h.normal, $0) - h.offset) < 1e-7 } }
    }

    /// The polytope minus the interior of the convex set `cut` (the intersection of its half-spaces),
    /// as overlapping convex pieces. Empty and flat pieces are dropped. An empty `cut` subtracts nothing.
    public func subtracting(halfSpaces cut: [HalfSpace]) -> [ConvexPolytope] {
        guard !cut.isEmpty else { return [self] }
        // Every vertex on the outer side of one plane: the cut misses the interior.
        if cut.contains(where: { h in vertices.allSatisfy { dot(h.normal, $0) >= h.offset - Self.tolerance } }) {
            return [self]
        }
        return cut.compactMap { h in
            // No vertex strictly outside this plane: its outer piece is empty or flat.
            guard vertices.contains(where: { dot(h.normal, $0) > h.offset + Self.tolerance }) else { return nil }
            let piece = ConvexPolytope(halfSpaces + [h.flipped])
            return piece.isDegenerate ? nil : piece
        }
    }

    /// The intersection with the convex set of `other`, or nil when it has no interior.
    public func intersecting(halfSpaces other: [HalfSpace]) -> ConvexPolytope? {
        let piece = ConvexPolytope(halfSpaces + other)
        return piece.isDegenerate ? nil : piece
    }

    /// The polytope moved by `p -> linear(p) + translation`. `linear` must be a rotation (an
    /// orthogonal map with determinant 1), such as a quarter turn written as a coordinate swap.
    public func mapped(_ linear: (Vector3D) -> Vector3D, translation t: Vector3D) -> ConvexPolytope {
        ConvexPolytope(
            halfSpaces: halfSpaces.map { h in
                let n = linear(h.normal)
                return HalfSpace(normal: n, offset: h.offset + dot(n, t))
            },
            vertices: vertices.map { linear($0) + t }
        )
    }

    public func translated(by t: Vector3D) -> ConvexPolytope { mapped({ $0 }, translation: t) }

    /// The prism of the convex polygon `outline` (in the XY plane) from `z.lowerBound` to `z.upperBound`.
    public static func prism(_ outline: [Vector2D], z: ClosedRange<Double>) -> ConvexPolytope {
        let polygon = counterclockwise(outline)
        // A hull of fewer than three points has no area; OpenSCAD's extrusion of it is empty.
        guard polygon.count >= 3 else { return ConvexPolytope(halfSpaces: [], vertices: []) }
        let sides = columnHalfSpaces(polygon)
        let caps = [HalfSpace(normal: Vector3D(0, 0, 1), offset: z.upperBound),
                    HalfSpace(normal: Vector3D(0, 0, -1), offset: -z.lowerBound)]
        let vertices = polygon.map { Vector3D($0.x, $0.y, z.lowerBound) } + polygon.map { Vector3D($0.x, $0.y, z.upperBound) }
        return ConvexPolytope(halfSpaces: sides + caps, vertices: vertices)
    }

    public static func box(x: ClosedRange<Double>, y: ClosedRange<Double>, z: ClosedRange<Double>) -> ConvexPolytope {
        prism([[x.lowerBound, y.lowerBound], [x.upperBound, y.lowerBound], [x.upperBound, y.upperBound], [x.lowerBound, y.upperBound]], z: z)
    }

    /// The side planes of the infinite prism along Z over the convex polygon `outline`. Empty for an
    /// empty outline.
    public static func columnHalfSpaces(_ outline: [Vector2D]) -> [HalfSpace] {
        let p = counterclockwise(outline)
        guard p.count >= 3 else { return [] }
        return p.indices.map { i in
            let a = p[i], b = p[(i + 1) % p.count]
            let n = Vector3D(b.y - a.y, -(b.x - a.x), 0)
            return HalfSpace(normal: n, offset: n.x * a.x + n.y * a.y)
        }
    }

    static func counterclockwise(_ p: [Vector2D]) -> [Vector2D] {
        var area = 0.0
        for i in p.indices { let a = p[i], b = p[(i + 1) % p.count]; area += a.x * b.y - b.x * a.y }
        return area < 0 ? p.reversed() : p
    }

    static func enumerateVertices(_ hs: [HalfSpace]) -> [Vector3D] {
        var points: [Vector3D] = []
        let n = hs.count
        guard n >= 4 else { return [] }
        for i in 0..<(n - 2) {
            for j in (i + 1)..<(n - 1) {
                for k in (j + 1)..<n {
                    let a = hs[i], b = hs[j], c = hs[k]
                    let bc = cross(b.normal, c.normal)
                    let det = dot(a.normal, bc)
                    guard abs(det) > 1e-12 else { continue }
                    let p = (bc * a.offset + cross(c.normal, a.normal) * b.offset + cross(a.normal, b.normal) * c.offset) / det
                    guard hs.allSatisfy({ dot($0.normal, p) <= $0.offset + tolerance }) else { continue }
                    if !points.contains(where: { q in dot(q - p, q - p) < 1e-14 }) { points.append(p) }
                }
            }
        }
        return points
    }
}

/// The convex hull of `points`, counterclockwise, without collinear points (Andrew's monotone chain).
///
/// The chain drops only exact non-left turns. A tolerance there would be wrong: when two points
/// have x a rounding error apart, the scan order is not the order along the boundary, and a
/// tolerant test then drops a true corner instead of the point beside it (the outer corner of
/// `profile_cutter`'s top front square, when the scoop's end lands a rounding error beyond that
/// square's x). Nearly collinear vertices, within 1e-9 of the chord between their neighbors, are
/// removed afterwards.
public func convexHull2D(_ points: [Vector2D]) -> [Vector2D] {
    let p = points.sorted { $0.x != $1.x ? $0.x < $1.x : $0.y < $1.y }
    guard p.count >= 3 else { return p }
    func turn(_ o: Vector2D, _ a: Vector2D, _ b: Vector2D) -> Double {
        (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
    }
    var lower: [Vector2D] = []
    for q in p {
        while lower.count >= 2 && turn(lower[lower.count - 2], lower[lower.count - 1], q) <= 0 { lower.removeLast() }
        lower.append(q)
    }
    var upper: [Vector2D] = []
    for q in p.reversed() {
        while upper.count >= 2 && turn(upper[upper.count - 2], upper[upper.count - 1], q) <= 0 { upper.removeLast() }
        upper.append(q)
    }
    var hull = Array(lower.dropLast() + upper.dropLast())
    var i = 0
    while hull.count > 3 && i < hull.count {
        let a = hull[(i + hull.count - 1) % hull.count], b = hull[i], c = hull[(i + 1) % hull.count]
        let chord = ((c.x - a.x) * (c.x - a.x) + (c.y - a.y) * (c.y - a.y)).squareRoot()
        if turn(a, b, c) <= 1e-9 * chord {
            hull.remove(at: i)
            i = max(i - 1, 0)
        } else {
            i += 1
        }
    }
    return hull
}

/// The convex polygon `polygon` cut to the half-plane `h` (Sutherland-Hodgman, one edge).
public func clipped(_ polygon: [Vector2D], to h: HalfPlane) -> [Vector2D] {
    var result: [Vector2D] = []
    for i in polygon.indices {
        let a = polygon[i], b = polygon[(i + 1) % polygon.count]
        let va = h.value(a), vb = h.value(b)
        if va <= 0 { result.append(a) }
        // The edge crosses the line strictly: add the crossing point.
        if (va < 0 && vb > 0) || (va > 0 && vb < 0) {
            let t = va / (va - vb)
            result.append(Vector2D(a.x + t * (b.x - a.x), a.y + t * (b.y - a.y)))
        }
    }
    return result
}

/// The convex polygon grown by `delta` with mitered corners, like OpenSCAD's `offset(delta = ...)`
/// (OpenSCAD uses an unlimited miter for `delta`). Each edge moves out by `delta`; each new vertex
/// is where neighboring moved edges meet. Counterclockwise in and out.
public func offsetMitered(_ polygon: [Vector2D], by delta: Double) -> [Vector2D] {
    let p = ConvexPolytope.counterclockwise(polygon)
    let n = p.count
    guard n >= 3 else { return p }
    // Edge i runs from p[i] to p[i + 1]; for a counterclockwise polygon its outward normal is (dy, -dx).
    let lines: [(point: Vector2D, direction: Vector2D)] = (0..<n).map { i in
        let a = p[i], b = p[(i + 1) % n]
        let d = Vector2D(b.x - a.x, b.y - a.y)
        let length = (d.x * d.x + d.y * d.y).squareRoot()
        let normal = Vector2D(d.y / length, -d.x / length)
        return (Vector2D(a.x + delta * normal.x, a.y + delta * normal.y), d)
    }
    // Vertex i is where the moved edges i - 1 and i meet.
    return (0..<n).map { i in
        let l1 = lines[(i + n - 1) % n], l2 = lines[i]
        let det = l1.direction.x * l2.direction.y - l1.direction.y * l2.direction.x
        let w = Vector2D(l2.point.x - l1.point.x, l2.point.y - l1.point.y)
        let t = (w.x * l2.direction.y - w.y * l2.direction.x) / det
        return Vector2D(l1.point.x + t * l1.direction.x, l1.point.y + t * l1.direction.y)
    }
}

/// The vertices of OpenSCAD's `circle(r, $fn = count)`, counterclockwise from angle 0.
public func openSCADCirclePoints(radius r: Double, count n: Int) -> [Vector2D] {
    (0..<n).map { k in
        let a = 360 * Double(k) / Double(n)
        return Vector2D(r * cosDegrees(a), r * sinDegrees(a))
    }
}

/// The vertices of OpenSCAD's `sphere(r)` with `segments` fragments: `(segments + 1) / 2` rings at
/// polar angles `180 * (i + 0.5) / rings` degrees, each with `segments` points from azimuth 0.
public func openSCADSphereVertices(radius r: Double, segments n: Int) -> [Vector3D] {
    let rings = (n + 1) / 2
    return (0..<rings).flatMap { i -> [Vector3D] in
        let phi = 180 * (Double(i) + 0.5) / Double(rings)
        let ringRadius = r * sinDegrees(phi), z = r * cosDegrees(phi)
        return (0..<n).map { j in
            let theta = 360 * Double(j) / Double(n)
            return Vector3D(ringRadius * cosDegrees(theta), ringRadius * sinDegrees(theta), z)
        }
    }
}

/// OpenSCAD's sphere with, for each vertex, the outward normals of the faces around it (its
/// normal cone) and a bound on how far a direction in that cone can be from the vertex direction.
struct SphereMesh: Sendable {
    let vertices: [Vector3D]
    let directions: [Vector3D]
    let faceNormals: [[Vector3D]]
    /// `2 sin(angle / 2)` for the largest angle between a vertex direction and its face normals:
    /// the length of `d - direction` for any unit `d` in the vertex's normal cone is at most this.
    let spread: [Double]

    init(radius r: Double, segments n: Int) {
        let rings = (n + 1) / 2
        let v = openSCADSphereVertices(radius: r, segments: n)
        func index(_ i: Int, _ j: Int) -> Int { i * n + (j % n + n) % n }
        func unit(_ a: Vector3D) -> Vector3D { a / dot(a, a).squareRoot() }
        // The quad between rings i and i + 1 and azimuths j and j + 1; its outward normal.
        func quadNormal(_ i: Int, _ j: Int) -> Vector3D {
            let a = v[index(i, j)], b = v[index(i, j + 1)], c = v[index(i + 1, j + 1)], d = v[index(i + 1, j)]
            let normal = unit(cross(c - a, d - b))
            return dot(normal, a + b + c + d) < 0 ? normal * -1 : normal
        }
        var normals: [[Vector3D]] = Array(repeating: [], count: v.count)
        for i in 0..<rings {
            for j in 0..<n {
                var f: [Vector3D] = []
                if i == 0 { f.append(Vector3D(0, 0, 1)) }
                if i == rings - 1 { f.append(Vector3D(0, 0, -1)) }
                if i > 0 { f += [quadNormal(i - 1, j - 1), quadNormal(i - 1, j)] }
                if i < rings - 1 { f += [quadNormal(i, j - 1), quadNormal(i, j)] }
                normals[index(i, j)] = f
            }
        }
        let dirs = v.map(unit)
        vertices = v
        directions = dirs
        faceNormals = normals
        spread = v.indices.map { k in
            normals[k].map { f in (dot(f - dirs[k], f - dirs[k])).squareRoot() }.max() ?? 2
        }
    }
}

/// True when the interiors of two pointed normal cones, given by unit generators, overlap: the
/// origin lies strictly inside the convex hull of `a` and the negated `b`. It does not when some
/// plane through the origin has all those vectors on one closed side, and such a plane, when
/// there is one, can be taken through two of them. Cones that only touch (the normals of parallel
/// faces of the two summands) do not overlap.
func normalConesOverlap(_ a: [Vector3D], _ b: [Vector3D]) -> Bool {
    let g = a + b.map { $0 * -1 }
    let epsilon = 1e-9
    for i in 0..<(g.count - 1) {
        for j in (i + 1)..<g.count {
            let y = cross(g[i], g[j])
            let length = dot(y, y).squareRoot()
            guard length > 1e-12 else { continue }
            var low = 0.0, high = 0.0
            for k in g.indices {
                let s = dot(y, g[k]) / length
                low = min(low, s); high = max(high, s)
            }
            if high <= epsilon || low >= -epsilon { return false }
        }
    }
    return true
}

extension ConvexPolytope {
    /// The vertices of the Minkowski sum of the polytope and `sphere`: the sums `v + s` whose normal
    /// cones overlap. Handing only these to the convex hull matters: the full set of pairwise sums
    /// has many points inside coplanar faces, on which the hull's output folds.
    func minkowskiVertices(_ sphere: SphereMesh) -> [Vector3D] {
        guard vertices.count >= 4 else { return [] }
        let cones: [[Vector3D]] = vertices.map { v in
            var normals: [Vector3D] = []
            for h in halfSpaces where abs(dot(h.normal, v) - h.offset) < 1e-7 {
                if !normals.contains(where: { dot($0 - h.normal, $0 - h.normal) < 1e-18 }) { normals.append(h.normal) }
            }
            return normals
        }
        var diameter = 0.0
        for p in vertices { for q in vertices { diameter = max(diameter, dot(p - q, p - q)) } }
        diameter = diameter.squareRoot()
        var result: [Vector3D] = []
        for k in sphere.vertices.indices {
            let d = sphere.directions[k]
            let support = vertices.map { dot(d, $0) }
            let top = support.max()!
            // v can only be extreme for a direction in this vertex's cone when its support gap in
            // the vertex direction is at most spread times the diameter.
            let slack = sphere.spread[k] * diameter + 1e-9
            for (i, v) in vertices.enumerated() where top - support[i] <= slack {
                if normalConesOverlap(cones[i], sphere.faceNormals[k]) { result.append(v + sphere.vertices[k]) }
            }
        }
        return result
    }
}

/// The Minkowski sum of the union of `pieces` with OpenSCAD's sphere: one convex hull per piece,
/// of the vertices of its sum with the sphere (`minkowskiVertices`), united.
public func minkowskiSum(_ pieces: [ConvexPolytope], sphereRadius r: Double, segments n: Int) -> any Geometry3D {
    let sphere = SphereMesh(radius: r, segments: n)
    return Union {
        for piece in pieces {
            piece.minkowskiVertices(sphere).convexHull()
        }
    }
}

/// How `fillet_cutter`'s `minkowski()` with a sphere is built.
public enum FilletConstruction: Sendable, Hashable {
    /// The exact Minkowski sum with OpenSCAD's polygonal sphere (`minkowskiSum`).
    case exact
    /// A round 3D offset of the pieces' union (Cadova `offset(amount:style: .round)`).
    case offset
}

/// The fillet construction and the sphere's segment count. A nil count takes it from the
/// environment's segmentation, as OpenSCAD takes it from `$fn`, `$fa` and `$fs`.
public struct FilletSettings: Sendable, Hashable {
    public var construction: FilletConstruction
    public var segments: Int?
    public init(construction: FilletConstruction = .exact, segments: Int? = nil) {
        self.construction = construction; self.segments = segments
    }
    public static let matchingEnvironment = FilletSettings()
}

/// `fillet_cutter(t)`: the union of `pieces` grown by a sphere of `radius` (`r_f2 - t / 1000`).
public struct FilletedPieces: Geometry3D {
    public let pieces: [ConvexPolytope]
    public let radius: Double
    public let settings: FilletSettings
    @Environment(\.segmentation) private var segmentation

    public init(pieces: [ConvexPolytope], radius: Double, settings: FilletSettings = .matchingEnvironment) {
        self.pieces = pieces; self.radius = radius; self.settings = settings
    }

    public var body: any Geometry3D {
        let n = settings.segments ?? segmentation.segmentCount(circleRadius: radius)
        switch settings.construction {
        case .exact:
            return minkowskiSum(pieces, sphereRadius: radius, segments: n)
        case .offset:
            return Union { for p in pieces { p.vertices.convexHull() } }.offset(amount: radius, style: .round)
        }
    }
}
