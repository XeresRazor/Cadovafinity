# Bin fillet spike: exact Minkowski sum against a 3D round offset

`fillet_cutter` in `gridfinity-rebuilt-utility.scad` grows each compartment cutter with
`minkowski() { ...; sphere(r_f2 - t / 1000); }`. This note compares two Cadova constructions of it
and records which one production uses.

- **(a) exact** (`FilletConstruction.exact`, `minkowskiSum` in `GridfinityRebuilt/Sources/GridfinityRebuilt/Minkowski.swift`):
  each cutter piece is a convex polytope; its sum with OpenSCAD's polygonal sphere is the convex
  hull of the vertex sums. Pieces are united.
- **(b) offset** (`FilletConstruction.offset`): `Union(pieces).offset(amount: r, style: .round)`,
  Cadova's distance-field offset.

## Setup

- Machine: Apple M4 Max (`sysctl -n machdep.cpu.brand_string`).
- OpenSCAD 2026.10 at `/opt/homebrew/bin/openscad`, `$fn = 64`.
- Swift tests: `GRIDFINITY_SPIKE=1 swift test --skip-update --no-parallel --filter FilletSpike`
  in `GridfinityRebuilt/`, debug build. The same run in a release build
  (`-c release -Xswiftc -enable-testing`) is recorded alongside.
- Reference cases (`GridfinityRebuilt/Reference/reference.scad`): `spike_sphere`, `spike_scoop`,
  `spike_tab`, `spike_cut3d`, `spike_tab_raw`. They use the plain polygon `spike_outline()`, the
  shape of `profile_cutter`.
- Wall time is a fresh `ModelFileGenerator.evaluate` that measures bounds and volume. CPU time is
  the process's user plus system time over the same run (`GridfinityTestSupport.processCPUSeconds`).
  Manifold runs on many threads, so CPU time is the guide to a single-threaded browser build.

## Building the exact sum

The convex hull of every pairwise vertex sum (40 piece vertices times 2048 sphere vertices, about
82,000 points of which about 2,200 are hull vertices) does not give a valid solid. Cadova's
`convexHull()` (Manifold's hull) returns meshes with inverted and folded triangles on these
inputs: 45 of 4828 triangles of `spike_tab` face the wrong way, its volume is 0.91 mm^3 too large,
and the symmetric difference against OpenSCAD measures negative (-0.016, -0.88 and -0.35 mm^3 for
scoop, tab and cut3d; -0.003, -0.24 and -10.1 mm^3 with degree-exact trigonometry). The input has
large exactly or nearly coplanar point sets: the prism's top face plus the sphere's top cap is
1280 coplanar points, and the 64-gon scoop arc has faces parallel to the sphere's equatorial quads.
OpenSCAD's result for the same pieces is convex (its own `hull()` matches it to 1e-7 mm^3) and
every vertex sum lies inside it.

`minkowskiSum` therefore hands the hull only the true vertices of the sum: `v + s` is a vertex
exactly when the normal cone of `v` in the piece (the normals of its planes tight at `v`) and the
normal cone of `s` in the sphere (the normals of the sphere faces around `s`) overlap in their
interiors. The test is whether the origin lies strictly inside the convex hull of the first
cone's generators and the second's negated ones. A conservative support-gap bound skips most pairs
before the test. With this the hull has no inconsistent triangle and the volumes agree with
OpenSCAD to 2e-4 mm^3 (float32 STL rounding). The sphere and circle points use sine and cosine
in degrees, exact at multiples of 90 degrees, as OpenSCAD's do; the vertex filter alone is what
makes the hull valid (the tests pass with libm trigonometry too).

`MinkowskiTests` checks the sums against OpenSCAD and also that the symmetric difference is not
negative, which is what a folded hull gives and what the upper limit alone accepts.

## Per-case accuracy and time (64 segments)

| Case | OpenSCAD time | (a) symmetric difference | (a) wall / CPU, debug | (a) wall / CPU, release | (b) symmetric difference | (b) wall / CPU, debug |
|---|---|---|---|---|---|---|
| spike_scoop | 0.1 s | 1.5e-6 mm^3 | 0.077 s / 0.101 s | 0.013 s / 0.026 s | 12.09 mm^3 | 0.042 s / 0.282 s |
| spike_tab | 0.1 s | 6.1e-6 mm^3 | 0.077 s / 0.097 s | 0.014 s / 0.036 s | 11.15 mm^3 | 0.044 s / 0.297 s |
| spike_cut3d | 0.1 s | 2.4e-6 mm^3 | 0.081 s / 0.103 s | 0.014 s / 0.038 s | 11.55 mm^3 | 0.044 s / 0.302 s |

(a) matches every case at the default tolerances (volume 1e-4 relative, bounds 0.05 mm,
symmetric difference 0.05 mm^3). (b) misses by about 11 to 12 mm^3 per case, over 200 times the
limit: it rounds to the true sphere at the offset's own cell size, not to OpenSCAD's polygon.

## Synthetic largest bin

A 6 x 6 floor block (251 mm square, 36.9 mm tall from z = 5.1) minus a 12 x 12 grid of cutters
(the scoop piece with radius 2.799 and the tab pieces with 2.8, turned into the bin frame).
"Shared" cutters are copies of one geometry, as identical compartments are; "distinct" cutters are
moved before the sum so that no hull is cached. Built without `withSegmentation`, as the page does.
Cadova's default segment count for r = 2.8 is 117.

| Variant | Shared wall / CPU, debug | Distinct wall / CPU, debug | Shared wall / CPU, release | Distinct wall / CPU, release | Volume |
|---|---|---|---|---|---|
| (a), 64 segments | 8.38 s / 123.9 s | 8.54 s / 126.6 s | 0.39 s / 5.36 s | 0.57 s / 7.90 s | 757479.95 mm^3 |
| (a), Cadova default (117) | 26.98 s / 389.4 s | 27.63 s / 390.7 s | 1.11 s / 15.72 s | 1.78 s / 25.18 s | 756476.70 mm^3 |
| (a), 45 segments | 4.76 s / 69.4 s | 4.89 s / 72.6 s | 0.23 s / 3.13 s | 0.35 s / 4.93 s | 758315.42 mm^3 |
| (b), Cadova default | 0.85 s / 11.1 s | 17.07 s / 236.9 s | 0.85 s / 10.66 s | 15.63 s / 228.1 s | 756114.58 mm^3 |

No variant reached 120 s of wall time. In (a), shared and distinct cost about the same, so the
time goes into the block's difference with the cutters, not into the hulls. A debug build runs
Manifold's C++ unoptimized and is about 20 times slower than release here.

## Decision

The budget is 4 s CPU for the shared synthetic bin.

- In the debug build every variant is over 4 s, (a) at 45 segments included (69.4 s) and (b)
  (11.1 s). That is the row "both over 4 s": (a) with `segments: 45`, and Task 8 lowers the
  compartment maximum until the 5 s rule holds (not below 6 per axis), named as a risk.
- In the release build (a) at Cadova's default count is over 4 s (15.7 s) and (a) at 45 segments
  is within it (3.13 s). That is the row "(a) matches, over 4 s at the default count, within 4 s
  at 45 segments": (a) with `segments: 45`.

Both rows give the same production value, OpenSCAD's own count for `r_f2` at `$fa = 8`,
`$fs = 0.25`, which is what the original renders with:

```swift
BinDesign.productionFillets = FilletSettings(construction: .exact, segments: 45)
```

(b) is not used: it is outside the reference tolerances by two orders of magnitude, and it is
not faster where it matters (10.7 s CPU shared in release, against 3.13 s for (a) at 45).

Tests and reference comparisons keep `FilletSettings.matchingEnvironment` (the sphere count from
the environment, 64 in tests). Whether the compartment maximum must come down depends on the
build the page ships (release WebAssembly, single-threaded and slower than native): Task 8
re-checks `productionFillets` on real bins with the same table.
