# GridfinityRebuilt

A Swift/Cadova port of parts of
[gridfinity-rebuilt-openscad](https://github.com/kennetek/gridfinity-rebuilt-openscad). It is
verified against OpenSCAD output. `../LiddedBin` is its first consumer.

License: this package is a port of
[gridfinity-rebuilt-openscad](https://github.com/kennetek/gridfinity-rebuilt-openscad), which is
released under the MIT License. This package is also MIT licensed (see `LICENSE`), and that file
carries the upstream copyright notice and permission text that the MIT License requires, plus
the notice of the Gridfinity system the upstream project is based on.

## Scope

Ported:

- `Dimensions`: the Gridfinity constants and derived values
- height math: `HeightMode`, `LipStyle`, `Dimensions.binHeight(_:mode:lip:snap:)`
- profiles: `baseProfile`, `wallProfile(height:innerWall:)`, `wallSubProfile(height:innerWall:)`, `lipelessWallProfile`
- `roundedRectangle2D` and `roundedRectangle`
- block base, block wall (`sweepRounded`, `blockWall`) and block bottom
- the base cell: `blockBaseHole`, `refinedHole`, `blockBase`, and `gridfinityBase`
- `BaseplateDimensions`, the baseplate constants
- `BinGeometry`, the `gridfinityInit` shell and `cut_move` placement
- the compartment cutters: `BlockCutter`, `BinGeometry.cut`, `cutEqual` and `cutCylinders`, with the
  cutter profiles (`cutterProfile`, `cutterTab`; the tab styles and scoops) and the tab constants
- `ConvexPolytope`, `minkowskiSum` and `FilletSettings`, the exact fillet construction
- the helpers `patternLinear` (both overloads), `patternCircular`, `copyMirror`, `roundedSquare` and `clamp`

Not yet ported: the lite bin. The standard bin and spiral vase customizers are in
`../GridfinityCustomizers`.

`wallProfile` and `wallSubProfile` take an optional `innerWall:`, the wall's width at its foot.
It defaults to `dWall / 2`, the value of gridfinity-rebuilt-utility.scad; the spiral vase passes
`nozzle * 2`, as gridfinity-spiral-vase.scad does.

## Fillets

`fillet_cutter` in the original grows each compartment cutter with `minkowski()` and a sphere.
Cadova has no Minkowski sum, so each cutter is split into convex pieces (`ConvexPolytope`) and
`minkowskiSum` adds OpenSCAD's own polygonal sphere to each piece exactly: the sum of a convex
piece and a sphere is the convex hull of the vertex sums, and only the true vertices of the sum
(those whose normal cones overlap) go into the hull, since hulling every pairwise sum gives
invalid meshes. The pieces are then united. This matches OpenSCAD to 2e-4 mm^3 where Cadova's 3D
round offset, the alternative (`FilletConstruction.offset`), is 11 to 12 mm^3 off per case. The
production setting is `FilletSettings(construction: .exact, segments: 45)`, OpenSCAD's own sphere
count for the fillet radius at `$fa = 8`, `$fs = 0.25`. On a synthetic 6x6 bin with a 12 x 12 grid
of cutters it takes 3.13 s of CPU time in a release build, against 10.7 s for the offset and
15.7 s for the exact sum at Cadova's default segment count. See
`../docs/superpowers/notes/2026-11-21-bin-fillet-spike.md`.

## Model

`Dimensions` carries every constant that OpenSCAD keeps as a global (`hBase`, `rBase`, `lGrid`,
`dWall`, `dDiv`, `dClear`, `hLip` and so on), plus the derived `dWall2` and `dMagic`.
`Dimensions.standard` uses the upstream defaults, including `dWall = 0.95`. A design that
overrides a constant in its own `.scad` file sets it on a copy, for example
`d.dWall = 1.6`, and derived values follow.

`BinGeometry` carries what OpenSCAD passes through special variables: `gridX` and `gridY`
(`$gxx`, `$gyy`), `height` (`$dh`), `internalHeight` (`$dh0`), `lipStyle` (`$style_lip`) and the
`Dimensions`. It offers:

- `shell(cutting:cornerSegments:)`: the solid bottom block (minus `cutting`) plus the wall
- `placed(x:y:w:h:_:)`: moves geometry to the middle of a compartment, like `cut_move`

`patternLinear(x:y:spacingX:spacingY:_:)` is the grid-of-copies helper.

`cornerSegments` overrides the segment count of the rounded corners so a fixed `$fn` in an
OpenSCAD reference can be matched exactly. Leave it nil normally.

## GridfinityTestSupport

A second library product for verification code. It imports `Testing`, so add it only to
`.testTarget` dependencies, never to a library or executable target. It provides:

- `ReferenceSet`: finds a package's `Reference/reference.json` and `Reference/stl/`.
  `ReferenceSet.containing(file:)` walks up from a source file to the nearest `Package.swift`.
- `expectMatchesReference(_:_:references:volumeTolerance:boundsTolerance:symmetricDifferenceTolerance:segments:)`:
  measures a Cadova geometry and compares volume (default 1e-4 relative), bounds (0.05 mm) and
  symmetric difference against the reference STL (default 0.05 mm^3).
- `measure`, `compare`, `symmetricDifferenceVolume`, `Metrics`.
- `measureSection(_:atZ:probes:segments:)`: slices a geometry at a height and returns a
  `LayerSection` (`z`, `area`, `loops`, `probes`). A `SectionProbe` is a straight line in the
  section, along X at y = `at` (`axis` "x") or along Y at x = `at` (`axis` "y"), from `from` to
  `to`; its `length` is how much of the line lies inside the section. The probes are short:
  their error is about 1.7e-5 relative, so the 1e-3 mm tolerance holds up to about 59 mm.
- `expectSectionsMatchReference(_:_:references:areaTolerance:areaFloor:probeTolerance:segments:)`:
  compares the sections recorded for a case with the geometry: area (1e-5 relative, at least
  1e-4 mm^2), loop count (exact) and probe lengths (1e-3 mm). It sees what volume, bounds and
  symmetric difference cannot: a 0.001 mm cut between two faces.
- `ReferenceSet.sections(_:)` reads a case's section entries.

Another package uses it like this:

```swift
// Package.swift
.testTarget(
    name: "MyTests",
    dependencies: [
        "MyModel", "Cadova",
        .product(name: "GridfinityTestSupport", package: "GridfinityRebuilt"),
    ],
    swiftSettings: [.interoperabilityMode(.Cxx)]
)
```

```swift
// a test file
import GridfinityTestSupport

@Test func matchesOpenSCAD() async throws {
    try await expectMatchesReference("my_case", myGeometry())
}
```

Without `references:`, the reference set is resolved from the calling test file, so each package
uses its own `Reference/` folder. Pass `ReferenceSet.containing()` explicitly to be certain.
The reference folder must contain `reference.json` (name to `volume`, `min`, `max`) and
`stl/<name>.stl`, and a case may add a `sections` list, one entry per cut height:

```json
"sections": [
  { "z": 0.5, "area": 123.4, "loops": 2,
    "probes": [ { "axis": "x", "at": 0.0, "from": -20.0, "to": 20.0, "length": 2.4 } ] }
]
```

`z` is the height, `area` the section's area in mm^2, `loops` its number of closed loops (outer
boundaries and holes), and each probe has an `axis` ("x" or "y"), `at`, `from`, `to` and the
measured `length`. `Reference/generate.py` slices the full-precision OpenSCAD STL to record them.
Every target that imports Cadova needs `.interoperabilityMode(.Cxx)`.

## Regenerating references

```
python3 -I Reference/generate.py            # all cases, or pass case names
swift test --skip-update
```

OpenSCAD is required (`/opt/homebrew/bin/openscad`). The script runs `Reference/reference.scad`
with `$fn = 64`, writes `Reference/reference.json` and `Reference/stl/<case>.stl`.
`Reference/stl/` is generated and git-ignored.

The suite has __REB__ tests, all passing (one is a known issue by design: a test that records that an inverted cube is an invalid mesh).

## Known limits

- Volume and bounding box alone cannot see some defects (a wrongly sized fillet can keep both
  almost unchanged). The symmetric difference check against the OpenSCAD mesh covers that: a
  mutation that halved one radius was caught at 0.74 mm^3 against a 0.05 mm^3 limit.
- Tessellation parity: OpenSCAD and Cadova place segment points differently, so comparing
  curved geometry needs matching segment counts. Use `cornerSegments` (16 for a quarter turn at
  `$fn = 64`) on the wall and shell.
- Reference STL float32 noise: reference STLs are float32 so that Cadova's mesh import does not
  collapse near-coincident vertices. The residual noise in symmetric difference is about 1e-7
  to 1e-2 mm^3, well under the 0.05 mm^3 limit.
