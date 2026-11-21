import Cadova
import Foundation

extension Dimensions {
    /// Ports OpenSCAD `profile_cutter(h, l, s)`: the cross-section of a compartment cutter, as the
    /// counterclockwise vertices of its convex outline. X is the depth from the back wall (u), Y the
    /// height (v). `binHeight` is `$dh`: the scoop radius is `max(s * $dh / 2 - r_f2, 0)`.
    /// `segments` is the scoop circle's segment count (OpenSCAD's `$fn`).
    public func cutterProfile(height h: Double, length l: Double, scoop s: Double, binHeight dh: Double, segments: Int) -> [Vector2D] {
        let r = rF2
        let scoop = max(s * dh / 2 - r, 0)
        let a = l - scoop - 2 * r          // x of the scoop circle's center
        func square(_ x0: Double, _ y0: Double) -> [Vector2D] {
            [[x0, y0], [x0 + 0.1, y0], [x0 + 0.1, y0 + 0.1], [x0, y0 + 0.1]]
        }
        var points: [Vector2D] = []
        if a > 0 { points += square(0, 0) }
        if scoop < h {
            points += square(l - 2 * r - 0.1, h - r / 2 - 0.1)   // mirror([1,1]) square(0.1) at (l - 2 r_f2, h - r_f2/2)
            points += square(0, h - r / 2 - 0.1)                 // mirror([0,1]) square(0.1) at (0, h - r_f2/2)
        }
        var front: [Vector2D]
        if scoop != 0 {
            // circle(scoop) intersected with mirror([0,1]) square(2*scoop): the quarter x >= a, y <= scoop
            front = openSCADCirclePoints(radius: scoop, count: segments).map { $0 + Vector2D(a, scoop) }
            front = clipped(front, to: HalfPlane(normal: [-1, 0], offset: -a))
            front = clipped(front, to: HalfPlane(normal: [0, 1], offset: scoop))
        } else {
            front = square(a - 0.1, 0)                           // mirror([1,0]) square(0.1) at (a, 0)
        }
        // The difference removes two rectangles. OpenSCAD makes a square only when both sides are
        // positive: square([-(l-scoop-2*r_f2), 2*h]) at (a, -1) exists only for a < 0, and
        // square([2*l, scoop]) at (0, h) only for a scoop.
        var pieces = [front]
        if a < 0 && h > 0 {
            pieces = pieces.flatMap { subtractingRectangle($0, x: a...0, y: -1...(2 * h - 1)) }
        }
        if scoop > 0 && l > 0 {
            pieces = pieces.flatMap { subtractingRectangle($0, x: 0...(2 * l), y: h...(h + scoop)) }
        }
        return convexHull2D(points + pieces.flatMap { $0 }).map { $0 + Vector2D(r, r) }
    }

    /// Ports OpenSCAD `profile_cutter_tab(h, tab, ang)`: the triangle `[[0,h], [tab,h],
    /// [0, h - tab * tan(ang)]]` grown by `r_f2` with mitered corners (`offset(delta = r_f2)`),
    /// counterclockwise. `angle` is in degrees. Empty when `tab <= 0`, as the OpenSCAD `if` is.
    public func cutterTab(height h: Double, tab: Double, angle: Double) -> [Vector2D] {
        guard tab > 0 else { return [] }
        let k = tab * tan(angle * .pi / 180)
        return offsetMitered([[0, h - k], [tab, h], [0, h]], by: rF2)
    }

    /// Ports OpenSCAD `transform_main(xlen)`: the extrusion along the local Z axis (w),
    /// `xlen - 2 r_f2` long and centered. Nil when that length is not positive, as OpenSCAD's
    /// `linear_extrude` of a non-positive height is empty.
    public func mainExtrusion(_ xlen: Double) -> ClosedRange<Double>? {
        let length = xlen - 2 * rF2
        return length > 0 ? (-length / 2)...(length / 2) : nil
    }

    /// Ports OpenSCAD `transform_tab(type, xlen, cut)`: the extrusions beside a partial tab.
    /// `type` is -1 (tab on the left, the cutter beside it at -w), 0 (tab in the middle, a cutter on
    /// both sides through `copy_mirror`) or 1 (tab on the right, mirrored). Empty when the length is
    /// not positive.
    public func tabExtrusions(type: Int, xlen: Double, cut: Double) -> [ClosedRange<Double>] {
        let length = (xlen - dTabw - abs(cut)) / Double(1 - (abs(type) - 1)) - 2 * rF2
        guard length > 0 else { return [] }
        let start = -xlen / 2 + rF2
        var spans = [start...(start + length)]
        if abs(type) != 1 { spans.append((-(start + length))...(-start)) }     // copy_mirror([0, 0, 1])
        if type == 1 { spans = spans.map { (-$0.upperBound)...(-$0.lowerBound) } }  // mirror([0, 0, 1])
        return spans
    }
}

/// The convex polygon `p` minus the closed rectangle `x` by `y`, as convex pieces whose union is
/// the difference: the parts of `p` left of, right of, below and above the rectangle. The pieces
/// overlap, which a hull does not mind. Pieces without area are dropped: they lie on the
/// rectangle's boundary, which the difference removes.
func subtractingRectangle(_ p: [Vector2D], x: ClosedRange<Double>, y: ClosedRange<Double>) -> [[Vector2D]] {
    let sides = [
        HalfPlane(normal: [1, 0], offset: x.lowerBound),    // x <= x0
        HalfPlane(normal: [-1, 0], offset: -x.upperBound),  // x >= x1
        HalfPlane(normal: [0, 1], offset: y.lowerBound),    // y <= y0
        HalfPlane(normal: [0, -1], offset: -y.upperBound),  // y >= y1
    ]
    return sides.map { clipped(p, to: $0) }.filter { polygonArea($0) > 1e-12 }
}

/// The unsigned area of a simple polygon (shoelace formula).
func polygonArea(_ p: [Vector2D]) -> Double {
    guard p.count >= 3 else { return 0 }
    var twice = 0.0
    for i in p.indices {
        let a = p[i], b = p[(i + 1) % p.count]
        twice += a.x * b.y - a.y * b.x
    }
    return abs(twice) / 2
}
