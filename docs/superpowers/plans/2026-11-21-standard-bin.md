# Gridfinity Components Phase 2 Implementation Plan: the standard bin

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Port the compartment cutters of `gridfinity-rebuilt-utility.scad` (`block_cutter` and its profiles, the fillets, `cut`, `cutEqual`, `cutCylinders`) to `GridfinityRebuilt`, add the standard bin model and its page to `GridfinityCustomizers` (executable `gridfinity-bin`), and publish it at `bins/standard/`.

**Architecture:** OpenSCAD builds each compartment cutter from 2D profiles, extrusions and booleans, then rounds every piece with `minkowski()` and a sphere. Cadova has no Minkowski operation. The port represents each cutter piece as a union of convex polytopes (intersections of half-spaces, with their vertices computed in Swift), so the Minkowski sum with OpenSCAD's own sphere is exact: the hull of the pairwise vertex sums per convex piece. A measured spike (Task 2) confirms the construction against OpenSCAD and against a 3D round offset, and fixes the production rule. The cutters become methods of `BinGeometry` (the `$gxx`, `$gyy`, `$dh`, `$dh0`, `$style_lip` carrier), and the bin's body reuses `BinGeometry.shell(cutting:)`, which is `gridfinityInit`'s `difference() { block_bottom(); children(); }` plus the wall. The bin model follows the baseplate's pattern: a plain configuration with `validated()`, an input type, a design value, a thin executable.

**Tech Stack:** Swift 6.3 and Cadova 1.3, Swift Testing, OpenSCAD 2026.10 (`/opt/homebrew/bin/openscad`), Python 3 stdlib, bash, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-11-20-gridfinity-components-design.md` (phase 2). Inventory: `docs/superpowers/notes/2026-11-20-gridfinity-component-inventory.md` (section 1 bins, 5.1 dependency graph, 5.3 quirks, 5.4 reference cases). Worked example: the phase 1 plan `docs/superpowers/plans/2026-11-20-gridfinity-components-phase1.md` and the baseplate in `GridfinityCustomizers`.

## Global Constraints

- Work in the worktree `/Users/shinohara/Downloads/3D Printing/Gridfinity/Cadovafinity-standard-bin` (called `$WT`), branch `standard-bin`. Change nothing outside `$WT`, with one exception after the user's confirmation in Task 13 Step 3 (the landing page repository). Reading outside it is fine (the OpenSCAD source, the main checkout's `.build` caches).
- Commits are made by the controller, not by the implementer: each task ends with the file list and the commit message, and the implementer stops there. Never run `git commit`, `git push`, `git tag` or `git commit --amend`. Pushing is a user step (Task 13).
- Every target that imports Cadova has `swiftSettings: [.interoperabilityMode(.Cxx)]`. `swift-tools-version: 6.3`, `platforms: [.macOS(.v15)]`.
- `GridfinityRebuilt` never uses `@Parameter`. All `@Parameter` declarations live in executable targets. `GridfinityRebuilt` holds the shared geometry (cutters, fillets, profiles); `GridfinityModels` holds the bin's configuration, validation, input and design. No new package.
- Numbers come from `standard.scad`, `gridfinity-rebuilt-utility.scad` and `gridfinity-rebuilt-bins.scad` in `/Users/shinohara/Downloads/3D Printing/Gridfinity/Lidded Bins/gridfinity-rebuilt-openscad/` (called `$OSC`) and are copied exactly. Never edit those files; patched copies are written by `generate.py` into git-ignored `Reference/generated/`. Nothing hardcodes values that `Dimensions` holds.
- Verification: every geometry module has OpenSCAD reference cases compared with `expectMatchesReference` (volume 1e-4 relative, bounds 0.05 mm, symmetric difference 0.05 mm^3). A case that needs another limit records the measured noise and its cause in a comment, and the limit is at most 10 times that noise and below the smallest defect its mutation check produces. Never widen a tolerance to hide a defect. Reference STLs are git-ignored.
- OpenSCAD cases use `-D '$fn=64'` and the Swift side measures at 64 segments (`GridfinityTestSupport.measure`). Wall and shell cases use `cornerSegments: 16`. Where OpenSCAD's `minkowski`, `rotate_extrude` or `circle` tessellates differently, find the cause and fix the construction, not the tolerance.
- Mutation checks: for every new geometry module, change one constant or transform, confirm a test fails, restore exactly (copy the file to `/tmp` first and `diff` after restoring).
- Build offline: `swift build --skip-update`, `swift test --skip-update`. Run `swift build` before `swift test` when an executable changed (catalog tests run the built executable). The sandbox blocks GitHub's API and the WebAssembly toolchain download; never edit allowlists. Steps marked **USER** are done by the user in their own terminal.
- Images: for every new geometry class (fillet, cutter, cylinders, whole bin) render at least one cross-section with `LiddedBin/Reference/tools/render_section.py`, write the PNG to `$WT/.superpowers/sdd/2026-11-21-standard-bin/images/` (git-ignored), open it with the Read tool and describe what it shows in the task report. Method: a temporary test (deleted afterwards) writes the Swift geometry as a binary STL to `/tmp/sb/<case>.stl` with `ModelFileGenerator.build(named:options: .format3D(.stl)) { geometry.withSegmentation(count: 64) }` and `write(to:)`; pass it as `BIN.stl` and the OpenSCAD reference STL as `LID.stl` with `LID_DZ` 0, so purple pixels are covered by both, blue only by Swift, orange only by OpenSCAD.
- No em dashes in code comments, docs or READMEs. State designs directly; no wording about earlier versions.
- Page text credits: Zachary Freedman and Voidstar Lab LLC (Gridfinity), Kenneth Hodson (gridfinity-rebuilt-openscad, MIT), ported by David Green; license MIT.
- Cadova spellings marked "confirm" below are written from the Cadova 1.3.0 sources (`.build/checkouts/Cadova/Sources/Cadova`); check them when the compiler disagrees and adjust the call, not the design.

## Quirk decisions

The bin's quirks from the inventory (5.3) and the ones found while transcribing `block_cutter`. "Verified" means the plan's author ran OpenSCAD on it at `$fn = 32` while writing this plan; the tasks re-run each at `$fn = 64` as a reference case.

| # | Behavior in the original | Decision | Verification |
|---|---|---|---|
| Q1 | `divx` and `divy` must both be above 0, else the bin is silently solid (same for `cdivx`, `cdivy`) | An explicit Interior choice (Compartments, Cylinders, Solid); compartment and cylinder counts are at least 1 per axis | `bins_default` (solid) through `interior = .solid`; validation and catalog tests (Tasks 6, 7, 9) |
| Q2 | `style_lip` is passed as the lip argument of `height()`: lip style 2 adds `h_lip` in every height mode, lip style 1 subtracts it in mode 2 | Keep (already ported in `binHeight`) | `bins_lip1_mode2`, `bins_lip2_mode2` bounds (Task 6) |
| Q3 | With `height_internal` set, `cut` moves each cutter down by `$dh - $dh0`. Verified on 3x2x6, `divx = divy = 2`, `height_internal = 10`: the compartments cut the whole reduced block down to the base slab (floor at `h_base + h_bot / 1.5` = 6.47 mm, no bottom fillets), the dividers end flat at the block top with truncated tabs (volume 91886 mm^3, against 135044 without the override and 159181 for the solid bin with it) | As the spec: the page offers the internal block height only for the Solid interior; `validated()` sets it to 0 for the other interiors. The design itself stays faithful (an unvalidated configuration reproduces the original) | `bins_internal_div` matched by the design, `bins_internal_solid`, a section image (Task 6) |
| Q4 | Holes sit at `l/2 - d_hole_from_side` from each sub-foot center; with sub-divided feet (half cells, `div_base` 2 to 4) they fall outside the foot. Verified: 1x1 with `div_base_x = div_base_y = 2` and `style_hole = 1` has the same volume as with `style_hole = 0` | Keep. The page's hole description says sub-divided feet get holes only with Only corners | `bins_divbase2_holes` against `bins_divbase2_noholes` (equal volumes) (Task 6) |
| Q5 | `pattern_circular(abs(l - d_hole_from_side/2) < 0.001 ? 1 : 4)` is never 1 | Dropped (already, in `blockBase`) | existing `BaseTests` |
| Q6 | `only_corners` uses `block_base_hole(style_hole)` even for style 4: magnet and screw cylinders, not refined holes, without the `2 * h_slit` lift | Keep the geometry. The page offers Only corners only for hole styles 1 to 3, and `validated()` clears it otherwise | `bins_corners_refined` matched by the design with an unvalidated configuration (Task 6); catalog test (Task 9) |
| Q7 | `pattern_linear` makes `ceil(x)` copies centered with the raw `x` | Ported (phase 1). Grid sizes on the page are multiples of 0.5, for which the automatic sub-division gives whole foot counts | `bins_corners_half`, `bins_half_0_5` (Task 6) |
| Q19 | `abs(s) > 0` accepts negative scoop weights | `validated()` clamps the scoop to 0...1 | validation test (Task 7) |
| Q21 | `gridfinity-rebuilt-bins.scad` line 88 calls `gridfinityInit(gridx, gridy, height(...), height_internal)` without `sl`, so `$style_lip` is always 0: lip styles 1 and 2 change only the height, the wall keeps its stacking lip and the cutters keep their lip relief cuts. Verified: 2x1, `gridz_define = 2`, `gridz = 40`, `style_lip = 1` reaches z = 40.0 with the lip; `style_lip = 2` reaches 47.096 | Fix: the port passes the lip style to the wall and the cutters, as `gridfinityInit`'s `sl` intends. `BinConfiguration.lipStyleShapesWall = true` by default; the preset `BinConfiguration.openSCADOriginal` sets it false and reproduces the file exactly. Verified with a patched copy that passes `l_grid, style_lip`: lip 1 tops out at 36.452 without a lip, lip 2 at 43.548, lip 0 is identical to the unpatched file (50592.484 mm^3 both) | `bins_lip{1,2}_mode2` (unpatched, preset) and `bins_lip{1,2}_mode2_fixed` (patched, default), `bins_lip0_patched` equals `bins_2x1x3_div2x1` (Task 6) |
| Q22 | `only_corners` with `style_hole = 0` still cuts four magnet holes (`block_base_hole(0)` is a magnet cylinder). Verified: 1x1x3 has 35255.716 mm^3, the same as `style_hole = 1`, against 35572.231 without | Keep the geometry; Only corners is offered only for hole styles 1 to 3 (as Q6) | `bins_corners_style0` matched with an unvalidated configuration (Task 6) |
| Q23 | The front lip triangle of a cutter without a scoop is cut when `y == 0`, not `ycutfirst`, so it also applies to a lipless bin | Keep | `cutter_lipless_noscoop` (Task 4) |
| Q24 | The two lip end cuts of `fillet_cutter(0)` are moved by `+0.001` in X and Z on both ends (asymmetric), those of `fillet_cutter(2)` are not | Keep | `cutter_partial_left`, `cutter_first_auto` (Task 4) |
| Q25 | In the overall-height mode (`gridz_define = 2`) the regular lip stands above `gridz` (`gridz = 40` gives 43.548 mm) | Keep; the page's description of Overall height says the lip is extra | `bins_lip*_mode2` bounds (Task 6) |
| Q26 | `zsmall = ($dh + h_base) / 7 < 3`: bins under 21 mm have no tabs at all and `style_tab` has no effect | Keep; the page lists Tab style only when tabs can appear (`BinDesign.tabsPossible`) | `cutter_zsmall_noscoop`, `bins_2x2x2_div2x2`, catalog test (Tasks 4, 6, 9) |
| Q27 | `cutCylinders` does not clip the cylinders; they cut only the floor block (the wall and the base are added after the difference). `padding = 2` is unused, the spacing uses the literal 2 | Keep; the page's ranges keep the inputs sensible | `init_cyl_*`, `bins_cyl_*` (Tasks 5, 6) |
| Q28 | `transform_main(xlen - ...)` gets a negative length when a compartment is under about 8.9 mm wide (`2 * r_f2 + 2 * v_cut_lip`); OpenSCAD then drops that piece | `validated()` allows at most 4 compartments per grid cell per axis (a 10.5 mm pitch, 9.0 mm compartments). The design still drops non-positive extrusions as OpenSCAD does | `bins_1x1x6_div4x4` (Task 6); validation test (Task 7) |
| Q29 | Auto tab alignment uses `x == 0`, not `xcutfirst`, so a lipless bin still gets a left tab in its first column | Keep | `cutter_lipless_noscoop` (Task 4) |

## File Structure

```
GridfinityRebuilt/                                   (modified)
  Sources/GridfinityRebuilt/
    Dimensions.swift                                 # + dTabh, dTabw, aTab
    Minkowski.swift                                  # new: HalfSpace, HalfPlane, ConvexPolytope, 2D helpers,
                                                     #      OpenSCAD circle and sphere points, minkowskiSum,
                                                     #      FilletConstruction, FilletSettings, FilletedPieces
    CutterProfiles.swift                             # new: profile_cutter, profile_cutter_tab, transform_main, transform_tab
    BlockCutter.swift                                # new: block_cutter as convex pieces with fillets
    BinCutters.swift                                 # new: BinGeometry.cut, cutEqual, cutCylinders
    BinGeometry.swift                                # + fillets setting
  Sources/GridfinityTestSupport/Timing.swift         # new: processCPUSeconds()
  Reference/reference.scad, generate.py              # + spike, profile, cutter, cut cases; raw (no-minkowski) variants
  Tests/GridfinityRebuiltTests/                      # + MinkowskiTests, FilletSpikeTests (opt-in), CutterProfileTests,
                                                     #   BlockCutterTests, BinCutTests
GridfinityCustomizers/                               (modified)
  Package.swift                                      # + gridfinity-bin product and target
  Sources/GridfinityModels/
    BinConfiguration.swift                           # new: enums, BinConfiguration, openSCADOriginal
    BinDesign.swift                                  # new: derived values and the bin geometry
    BinInput.swift                                   # new: BinLimits, validated(), BinInput, ParameterChoice conformances
  Sources/gridfinity-bin/main.swift                  # new: Project, @Parameters
  Tests/GridfinityModelsTests/                       # + BinTests, BinValidationTests, BinInputTests,
                                                     #   BinCatalogTests, BinBuildTimeTests (opt-in)
  Reference/generate.py                              # + bins.scad cases and the lip patch
  README.md                                          # + the bin page
.github/site-layout.json                             # + the standard bin entry
README.md, GridfinityRebuilt/README.md               # links and scope
docs/superpowers/notes/2026-11-21-bin-fillet-spike.md   # spike results and decision
docs/superpowers/notes/2026-11-21-bin-build-times.md    # benchmark and limits
```

### The OpenSCAD cutter, in the frame the port uses

`block_cutter(x, y, w, h, t, s)` (utility lines 304 to 411) builds four groups of pieces in a local frame and then places them with `translate([0, ylen/2, h_base + h_bot]) rotate([90, 0, -90])`. In this plan the local axes are called u (OpenSCAD local x: depth, 0 at the back wall, growing toward the front), v (local y: height) and w (local z: along the compartment's width). `rotate([90, 0, -90])` maps local `(u, v, w)` to world `(-w, -u, v)`, so the full placement is world `(-w, ylen/2 - u, v + h_base + h_bot)`: tabs are at the back (+Y), the scoop at the front (-Y), local +w is world -X (the left wall, where `x == 0`).

The four groups, each wrapped in `fillet_cutter(t)` = `minkowski() { children(); sphere(r = r_f2 - t/1000); }`:

- `t = 3` and `t = 2` (only when `!zsmall && xlen - d_tabw > 4*r_f2 && t != 0 && t != 5`): the cutter volume beside a partial tab, extruded by `transform_tab`.
- `t = 1`: the cutter under the tab (`profile_cutter` shifted by `cut`), full width less the lip end cuts.
- `t = 0`: the main cutter, `profile_cutter` minus the tab triangle (and minus the front lip triangle when there is no scoop), full width, minus the 45 degree lip end cuts.

The Minkowski sum is taken in the local frame, so OpenSCAD's sphere has its poles on local w. The port computes it in the same frame and transforms the result afterwards.

---

### Task 1: Scaffolding: the gridfinity-bin product and the bins reference harness

**Files:**
- Modify: `GridfinityCustomizers/Package.swift`, `GridfinityCustomizers/Reference/generate.py`, `GridfinityCustomizers/README.md`
- Create: `GridfinityCustomizers/Sources/gridfinity-bin/main.swift` (stub)

**Interfaces:**
- Produces: the executable product `gridfinity-bin` (target `gridfinity-bin`, depending on `GridfinityModels` and `Cadova`); `Reference/generate.py` able to run cases on `$OSC/gridfinity-rebuilt-bins.scad` directly with `-D` defines (`BIN_CASES`), next to the baseplate cases.

- [ ] **Step 1: Offline build in the worktree.** From `$WT/GridfinityCustomizers` run `swift build --skip-update`. If it fails because dependencies cannot be fetched, copy only the dependency caches from the main checkout and retry:

```bash
WT="/Users/shinohara/Downloads/3D Printing/Gridfinity/Cadovafinity-standard-bin"
MAIN="/Users/shinohara/Downloads/3D Printing/Gridfinity/Cadovafinity"
for p in GridfinityCustomizers GridfinityRebuilt LiddedBin; do
  mkdir -p "$WT/$p/.build"
  cp -R "$MAIN/$p/.build/repositories" "$MAIN/$p/.build/checkouts" "$WT/$p/.build/"
done
```

Do not copy `workspace-state.json`: it records the absolute path of the `../GridfinityRebuilt` path dependency, and a copy would build against the main checkout's library. After the build, check `grep -o 'Cadovafinity-standard-bin/GridfinityRebuilt' .build/workspace-state.json` prints a match. Run `swift test --skip-update` in all three packages and record the test counts (the baseline for Task 12).

- [ ] **Step 2: `Package.swift`.** Add the product `.executable(name: "gridfinity-bin", targets: ["gridfinity-bin"])` after `gridfinity-baseplate`, and the target:

```swift
.executableTarget(
    name: "gridfinity-bin",
    dependencies: ["GridfinityModels", "Cadova"],
    swiftSettings: [.interoperabilityMode(.Cxx)]
),
```

- [ ] **Step 3: Stub `Sources/gridfinity-bin/main.swift`**, replaced in Task 9:

```swift
import Cadova
import GridfinityModels

// The standard bin customizer's project. Task 9 of the standard bin plan fills it in.
await Project(packageRelative: "Models") {
    await Model("Bin") {
        Box([10, 10, 10])
    }
}
```

- [ ] **Step 4: `Reference/generate.py`.** Add the bins file and its case table, and route each case to its source. Keep everything the baseplate cases use.

```python
BINS_SCAD = (HERE / "../../../Lidded Bins/gridfinity-rebuilt-openscad/gridfinity-rebuilt-bins.scad").resolve()

# Whole bins: gridfinity-rebuilt-bins.scad run directly with -D defines (it builds its model on
# include). Case name -> list of NAME=VALUE defines.
BIN_CASES = {
    "bins_default": [],
}
CASES.update(BIN_CASES)
```

In `run_case`, choose the source as `defs_scad()` for `DEFS_CASES`, `BINS_SCAD` for names in `BIN_CASES`, else `SCAD`. Update the module docstring: it now runs two OpenSCAD files. Run `python3 -I Reference/generate.py bins_default` from `GridfinityCustomizers/`; expect `bins_default` in `reference.json` with min `[-62.752, -41.752, 0]` and max `[62.752, 41.752, 45.548]` (3x2x6 with the lip), and `Reference/stl/bins_default.stl`.

- [ ] **Step 5: README.** In `GridfinityCustomizers/README.md` add `gridfinity-bin` to the list of executables ("the standard bin customizer page's project") and, under "Reference models", that cases named `bins_*` run `gridfinity-rebuilt-bins.scad`.

- [ ] **Step 6: Verify.** `swift build --skip-update && swift test --skip-update` from `GridfinityCustomizers/` passes with the same count as Step 1; `swift run --skip-update gridfinity-bin` writes `Models/Bin.3mf`.

- [ ] **Step 7: Commit** (controller). Files: `GridfinityCustomizers/Package.swift`, `Sources/gridfinity-bin/main.swift`, `Reference/generate.py`, `Reference/reference.json`, `README.md`. Message: `Add the gridfinity-bin product and the bins reference harness`.

---

### Task 2: Fillet spike: exact Minkowski sum against a 3D round offset

**Files:**
- Create: `GridfinityRebuilt/Sources/GridfinityRebuilt/Minkowski.swift`, `GridfinityRebuilt/Sources/GridfinityTestSupport/Timing.swift`
- Modify: `GridfinityRebuilt/Reference/reference.scad`, `GridfinityRebuilt/Reference/generate.py`
- Test: `GridfinityRebuilt/Tests/GridfinityRebuiltTests/MinkowskiTests.swift` (permanent), `FilletSpikeTests.swift` (opt-in, `GRIDFINITY_SPIKE=1`)
- Create: `docs/superpowers/notes/2026-11-21-bin-fillet-spike.md`

**Interfaces:**
- Produces (all `public` in `GridfinityRebuilt`):
  - `struct HalfSpace { normal: Vector3D; offset: Double }` (the closed set `normal · p <= offset`, normal of length 1) with `flipped`.
  - `struct HalfPlane { normal: Vector2D; offset: Double }` (2D, same convention).
  - `struct ConvexPolytope { halfSpaces: [HalfSpace]; vertices: [Vector3D] }` with `init(_ halfSpaces:)` (vertex enumeration), `static func prism(_ outline: [Vector2D], z: ClosedRange<Double>) -> ConvexPolytope`, `static func box(x:y:z:) -> ConvexPolytope`, `static func columnHalfSpaces(_ outline: [Vector2D]) -> [HalfSpace]`, `isDegenerate`, `subtracting(halfSpaces:) -> [ConvexPolytope]`, `intersecting(halfSpaces:) -> ConvexPolytope?`, `mapped(_ linear:translation:) -> ConvexPolytope`, `translated(by:)`.
  - `func convexHull2D(_ points: [Vector2D]) -> [Vector2D]`, `func clipped(_ polygon: [Vector2D], to: HalfPlane) -> [Vector2D]`, `func offsetMitered(_ polygon: [Vector2D], by: Double) -> [Vector2D]`.
  - `func openSCADCirclePoints(radius: Double, count: Int) -> [Vector2D]`, `func openSCADSphereVertices(radius: Double, segments: Int) -> [Vector3D]`.
  - `func minkowskiSum(_ pieces: [ConvexPolytope], sphereRadius: Double, segments: Int) -> any Geometry3D`.
  - `enum FilletConstruction { case exact, offset }`, `struct FilletSettings { construction: FilletConstruction = .exact; segments: Int? = nil; static let matchingEnvironment }`, `struct FilletedPieces: Geometry3D` (`fillet_cutter`).
  - `GridfinityTestSupport.processCPUSeconds() -> Double` (user plus system CPU time of the process, from `getrusage`).
- Consumes: nothing new.

The two constructions compared:

- **(a) exact.** Minkowski sums distribute over unions, and the sum of two convex polytopes is the convex hull of all pairwise vertex sums. Each cutter piece is a union of convex polytopes (Tasks 3 and 4 produce them), and the sphere is OpenSCAD's: `(n + 1) / 2` rings at polar angles `180 * (i + 0.5) / rings` degrees, each with `n` points from azimuth 0 (checked on OpenSCAD 2026.10 at `$fn = 8`: 4 rings at 22.5, 67.5, 112.5 and 157.5 degrees, azimuths 0, 45, ... 315). This is the 3D version of what `SkeletonProfile` in `GridfinityCustomizers/Sources/GridfinityModels/BaseplateCutters.swift` does for the baseplate's 2D skeleton (read it).
- **(b) offset.** `Union(pieces).offset(amount: r, style: .round)` (Cadova `Geometry3D.offset(amount:style:)`, distance-field based). It rounds to the true sphere, not to OpenSCAD's polygonal one, so a nonzero symmetric difference is expected.

- [ ] **Step 1: Reference cases** in `GridfinityRebuilt/Reference/reference.scad`, before the `// CASES:` marker. They use plain polygons, so the spike needs none of the cutter port:

```openscad
else if (case == "spike_sphere") { sphere(r = r_f2); }
else if (case == "spike_scoop") {
    minkowski() {
        translate([0, 0, -7]) linear_extrude(14) spike_outline();
        sphere(r = r_f2);
    }
}
else if (case == "spike_tab") {
    minkowski() {
        translate([0, 0, -7]) linear_extrude(14) difference() {
            spike_outline();
            offset(delta = r_f2) polygon([[0, 34.8], [15.85, 34.8], [0, 34.8 - 15.85 * tan(36)]]);
        }
        sphere(r = r_f2);
    }
}
else if (case == "spike_cut3d") {
    minkowski() {
        difference() {
            translate([0, 0, -7]) linear_extrude(14) spike_outline();
            translate([10, 0, 7]) rotate([0, 90, 0]) translate([0, 0, -20]) linear_extrude(40)
                offset(delta = r_f2) polygon([[0, 34.8], [3.5, 34.8], [0, 31.3]]);
        }
        sphere(r = r_f2 - 1/1000);
    }
}
else if (case == "spike_tab_raw") {
    translate([0, 0, -7]) linear_extrude(14) difference() {
        spike_outline();
        offset(delta = r_f2) polygon([[0, 34.8], [15.85, 34.8], [0, 34.8 - 15.85 * tan(36)]]);
    }
}
```

and at the end of the file (module definitions may follow their use in OpenSCAD):

```openscad
// The outline used by the fillet spike: like profile_cutter, three small squares and a scoop arc.
module spike_outline() {
    hull() {
        translate([2.8, 2.8]) square(0.1);
        translate([2.8, 33.4]) square(0.1);
        translate([14, 33.4]) square(0.1);
        translate([6, 12.5]) intersection() { circle(9.7); mirror([0, 1]) square(19.4); }
    }
}
```

Add the five names to `CASES` in `generate.py` and run `python3 -I Reference/generate.py spike_sphere spike_scoop spike_tab spike_cut3d spike_tab_raw`. Record OpenSCAD's time per case (add the same `time.monotonic()` print as the customizers' `generate.py` has).

- [ ] **Step 2: Failing tests** (`MinkowskiTests.swift`). The spike shapes are built from explicit points that mirror the OpenSCAD source:

```swift
import Testing
import Foundation
import Cadova
import GridfinityTestSupport
@testable import GridfinityRebuilt

struct MinkowskiTests {
    let refs = ReferenceSet.containing()

    static func square(_ x: Double, _ y: Double) -> [Vector2D] {
        [[x, y], [x + 0.1, y], [x + 0.1, y + 0.1], [x, y + 0.1]]
    }

    /// `spike_outline()`: hull of three 0.1 squares and the lower right quarter of circle(9.7) at (6, 12.5).
    static func outline(segments: Int = 64) -> [Vector2D] {
        let center = Vector2D(6, 12.5)
        var arc = openSCADCirclePoints(radius: 9.7, count: segments).map { $0 + center }
        arc = clipped(arc, to: HalfPlane(normal: [-1, 0], offset: -center.x))   // x >= 6
        arc = clipped(arc, to: HalfPlane(normal: [0, 1], offset: center.y))     // y <= 12.5
        return convexHull2D(square(2.8, 2.8) + square(2.8, 33.4) + square(14, 33.4) + arc)
    }

    static var scoopPiece: ConvexPolytope { .prism(outline(), z: -7...7) }

    /// offset(delta = r_f2) of the tab triangle, counterclockwise.
    static var tabTriangle: [Vector2D] {
        let k = 15.85 * tan(36 * Double.pi / 180)
        return offsetMitered([[0, 34.8 - k], [15.85, 34.8], [0, 34.8]], by: 2.8)
    }

    static var tabPieces: [ConvexPolytope] {
        scoopPiece.subtracting(halfSpaces: ConvexPolytope.columnHalfSpaces(tabTriangle))
    }

    /// spike_cut3d's cut: the lip triangle prism, rotate([0, 90, 0]) maps (x, y, z) to (z, y, -x).
    static var cut3dPieces: [ConvexPolytope] {
        let lip = offsetMitered([[0, 31.3], [3.5, 34.8], [0, 34.8]], by: 2.8)
        let prism = ConvexPolytope.prism(lip, z: -20...20)
            .mapped({ Vector3D($0.z, $0.y, -$0.x) }, translation: Vector3D(10, 0, 7))
        return scoopPiece.subtracting(halfSpaces: prism.halfSpaces)
    }

    /// (case, pieces, sphere radius), shared with FilletSpikeTests.
    static var cases: [(String, [ConvexPolytope], Double)] {
        [("spike_scoop", [scoopPiece], 2.8), ("spike_tab", tabPieces, 2.8), ("spike_cut3d", cut3dPieces, 2.8 - 0.001)]
    }

    @Test func `OpenSCAD's sphere points give OpenSCAD's sphere`() async throws {
        try await expectMatchesReference("spike_sphere", openSCADSphereVertices(radius: 2.8, segments: 64).convexHull(), references: refs)
    }

    @Test func `the decomposition of a profile minus the tab triangle matches OpenSCAD`() async throws {
        try await expectMatchesReference("spike_tab_raw", Union(Self.tabPieces.map { $0.vertices.convexHull() }), references: refs)
    }

    @Test func `exact Minkowski sums match OpenSCAD`() async throws {
        for (name, pieces, radius) in Self.cases {
            try await expectMatchesReference(name, minkowskiSum(pieces, sphereRadius: radius, segments: 64), references: refs)
        }
    }

    @Test func `polytope basics`() {
        let box = ConvexPolytope.box(x: 0...2, y: 0...3, z: 0...4)
        #expect(box.vertices.count == 8 && !box.isDegenerate)
        // A cut that misses leaves the box whole; a slab cut through the middle leaves two pieces.
        #expect(box.subtracting(halfSpaces: ConvexPolytope.box(x: 5...6, y: 0...1, z: 0...1).halfSpaces).count == 1)
        let slab = ConvexPolytope.box(x: 0.5...1.5, y: -1...4, z: -1...5)
        let pieces = box.subtracting(halfSpaces: slab.halfSpaces)
        #expect(pieces.count == 2)
        #expect(pieces.allSatisfy { p in p.vertices.allSatisfy { $0.x <= 0.5 + 1e-9 || $0.x >= 1.5 - 1e-9 } })
        // Subtracting nothing returns the polytope itself.
        #expect(box.subtracting(halfSpaces: []).count == 1)
        // Two touching halves have a flat intersection.
        #expect(box.intersecting(halfSpaces: ConvexPolytope.box(x: 2...3, y: 0...3, z: 0...4).halfSpaces) == nil)
    }
}
```

`Vector2D` literals like `[-1, 0]` and `+` on vectors: confirm (the baseplate's `SkeletonProfile` uses both).

- [ ] **Step 3: Run, expect a build error** (`swift test --skip-update --filter MinkowskiTests` from `GridfinityRebuilt/`).

- [ ] **Step 4: Implement `Minkowski.swift`.**

```swift
import Cadova
import Foundation

// File-private, so they cannot clash with any Cadova vector function of the same name.
fileprivate func dot(_ a: Vector3D, _ b: Vector3D) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
fileprivate func cross(_ a: Vector3D, _ b: Vector3D) -> Vector3D {
    Vector3D(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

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
public func convexHull2D(_ points: [Vector2D]) -> [Vector2D] { /* standard monotone chain, cross <= 1e-12 drops */ }

/// The convex polygon `polygon` cut to the half-plane `h` (Sutherland-Hodgman, one edge).
public func clipped(_ polygon: [Vector2D], to h: HalfPlane) -> [Vector2D] { /* keep value <= 0, add crossings */ }

/// The convex polygon grown by `delta` with mitered corners, like OpenSCAD's `offset(delta = ...)`
/// (OpenSCAD uses an unlimited miter for `delta`). Each edge moves out by `delta`; each new vertex
/// is where neighboring moved edges meet. Counterclockwise in and out.
public func offsetMitered(_ polygon: [Vector2D], by delta: Double) -> [Vector2D] { /* line intersections */ }

/// The vertices of OpenSCAD's `circle(r, $fn = count)`, counterclockwise from angle 0.
public func openSCADCirclePoints(radius r: Double, count n: Int) -> [Vector2D] {
    (0..<n).map { k in
        let a = 2 * Double.pi * Double(k) / Double(n)
        return Vector2D(r * cos(a), r * sin(a))
    }
}

/// The vertices of OpenSCAD's `sphere(r)` with `segments` fragments: `(segments + 1) / 2` rings at
/// polar angles `180 * (i + 0.5) / rings` degrees, each with `segments` points from azimuth 0.
public func openSCADSphereVertices(radius r: Double, segments n: Int) -> [Vector3D] {
    let rings = (n + 1) / 2
    return (0..<rings).flatMap { i -> [Vector3D] in
        let phi = Double.pi * (Double(i) + 0.5) / Double(rings)
        let ringRadius = r * sin(phi), z = r * cos(phi)
        return (0..<n).map { j in
            let theta = 2 * Double.pi * Double(j) / Double(n)
            return Vector3D(ringRadius * cos(theta), ringRadius * sin(theta), z)
        }
    }
}

/// The Minkowski sum of the union of `pieces` with OpenSCAD's sphere: one convex hull of the
/// pairwise vertex sums per piece, united.
public func minkowskiSum(_ pieces: [ConvexPolytope], sphereRadius r: Double, segments n: Int) -> any Geometry3D {
    let sphere = openSCADSphereVertices(radius: r, segments: n)
    return Union {
        for piece in pieces {
            piece.vertices.flatMap { v in sphere.map { v + $0 } }.convexHull()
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
```

Write the three 2D helper bodies in full (each about 15 lines). Confirm: `[Vector3D].convexHull()` (Cadova `Sequence<Vector3D>.convexHull()`), `Vector3D` `+`, `-`, `* Double` and `/ Double`, `@Environment(\.segmentation)` in a `Geometry3D` struct (as `SkeletonProfile` reads it in 2D), `Geometry3D.offset(amount:style:)`.

`Timing.swift` in `GridfinityTestSupport`:

```swift
import Foundation

/// The CPU time (user plus system) the process has used, in seconds. A browser builds a model on one
/// thread, so the CPU time of a native build is a closer guide to the page's build time than the wall time.
public func processCPUSeconds() -> Double {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }
    return seconds(usage.ru_utime) + seconds(usage.ru_stime)
}
```

- [ ] **Step 5: Run; expect PASS.** If `spike_sphere` fails, read the vertices of `Reference/stl/spike_sphere.stl` (distinct z values are the rings, the azimuth of a ring's first vertex its phase) and correct `openSCADSphereVertices`; record what OpenSCAD does. If a Minkowski case fails while `spike_tab_raw` and `spike_sphere` pass, compare piece by piece (export single hulls against scratch OpenSCAD `minkowski` runs of the same piece). Mutations: the ring angle `i + 0.5` to `i + 0.4`; the `h.flipped` in `subtracting` to `h`; `2.8 - 0.001` to `2.8` in the `spike_cut3d` case. Each must fail a test.

- [ ] **Step 6: Spike measurements** (`FilletSpikeTests.swift`, opt-in):

```swift
import Testing
import Foundation
import Cadova
import GridfinityTestSupport
@testable import GridfinityRebuilt

/// The fillet spike. Run with
/// `GRIDFINITY_SPIKE=1 swift test --skip-update --no-parallel --filter FilletSpike`.
/// Each timing is a fresh `ModelFileGenerator.evaluate` that measures bounds and volume, so the
/// whole tree is built. CPU time is the process's user plus system time over the run.
struct FilletSpikeTests {
    static let enabled = ProcessInfo.processInfo.environment["GRIDFINITY_SPIKE"] == "1"
    let refs = ReferenceSet.containing()

    func time(_ g: any Geometry3D) async throws -> (wall: Double, cpu: Double, volume: Double) {
        let cpu0 = processCPUSeconds()
        var volume = 0.0
        let wall = try await ContinuousClock().measure {
            volume = try await ModelFileGenerator.evaluate { e in
                _ = await e.bounds(of: g)
                return await e.measurements(of: g).volume
            }
        }
        let w = Double(wall.components.seconds) + Double(wall.components.attoseconds) / 1e18
        return (w, processCPUSeconds() - cpu0, volume)
    }

    @Test(.enabled(if: enabled)) func `accuracy and time per case`() async throws {
        for (name, pieces, radius) in MinkowskiTests.cases {
            let exact = minkowskiSum(pieces, sphereRadius: radius, segments: 64)
            let offset = Union { for p in pieces { p.vertices.convexHull() } }.offset(amount: radius, style: .round)
            for (label, g) in [("exact", exact), ("offset", offset)] {
                let sd = try await symmetricDifferenceVolume(g, against: refs.stlURL(name))
                let t = try await time(g.withSegmentation(count: 64))
                print("SPIKE | \(name) | \(label) | symdiff \(sd) mm^3 | wall \(t.wall) s | cpu \(t.cpu) s")
            }
        }
    }

    /// The stand-in for the largest bin the page is likely to allow: a 6 x 6 floor block (251 mm
    /// square, 36.9 mm tall from z = 5.1) minus a 12 x 12 grid (21 mm pitch) of cutters, each the
    /// spike's scoop piece (fillet radius 2.799) and its tab pieces (2.8), turned into the bin frame
    /// with rotate([90, 0, -90]). With `distinct`, each cutter's pieces are moved before the sum, so
    /// no two hulls are equal and Cadova's cache cannot share them; without it the cutters are
    /// copies, as the identical interior compartments of a real bin are.
    func syntheticBin(distinct: Bool, settings: FilletSettings) -> any Geometry3D {
        func cutter(_ shift: Vector3D) -> any Geometry3D {
            Union {
                FilletedPieces(pieces: [MinkowskiTests.scoopPiece.translated(by: shift)], radius: 2.799, settings: settings)
                FilletedPieces(pieces: MinkowskiTests.tabPieces.map { $0.translated(by: shift) }, radius: 2.8, settings: settings)
            }
            .rotated(x: 90°, z: -90°)
        }
        let shared = cutter(.zero)
        return Box([251, 251, 36.9]).aligned(at: .centerXY).translated(z: 5.1).subtracting {
            for i in 0..<12 {
                for j in 0..<12 {
                    let x = -115.5 + 21 * Double(i), y = -115.5 + 21 * Double(j)
                    if distinct {
                        // local (u, v, w) maps to world (-w, -u, v): a world shift (x, y) is local (-y, 0, -x)
                        cutter(Vector3D(-y, 0, -x)).translated(z: 7.2)
                    } else {
                        shared.translated(x: x, y: y, z: 7.2)
                    }
                }
            }
        }
    }

    @Test(.enabled(if: enabled)) func `synthetic largest bin`() async throws {
        let variants: [(String, FilletSettings)] = [
            ("exact, 64 segments", FilletSettings(construction: .exact, segments: 64)),
            ("exact, Cadova default segmentation", FilletSettings(construction: .exact)),
            ("exact, 45 segments (OpenSCAD $fa 8, $fs 0.25)", FilletSettings(construction: .exact, segments: 45)),
            ("offset, Cadova default segmentation", FilletSettings(construction: .offset)),
        ]
        for (label, settings) in variants {
            for distinct in [false, true] {
                let t = try await time(syntheticBin(distinct: distinct, settings: settings))
                print("SPIKE BIN | \(label) | distinct \(distinct) | wall \(t.wall) s | cpu \(t.cpu) s | volume \(t.volume)")
            }
        }
        print("SPIKE | Cadova default count for r 2.8: \(Segmentation.defaults.segmentCount(circleRadius: 2.8))")
    }
}
```

The synthetic bin is built without `withSegmentation`, so the "default segmentation" variants run as the page would. Run it (expect the default count for r 2.8 to print 117). If one variant takes over 120 s, stop it and record "over 120 s".

- [ ] **Step 7: Record and decide** in `docs/superpowers/notes/2026-11-21-bin-fillet-spike.md`: machine (`sysctl -n machdep.cpu.brand_string`), build configuration (debug), the per-case table (symmetric difference and time for (a) and (b)), OpenSCAD's own time per case, the synthetic bin table (wall and CPU, shared and distinct), and the decision by this table. The budget is 4 s CPU for the shared synthetic bin (the 5 s rule of Task 8 less about 1 s for the wall and the base, measured in Task 8):

| Outcome | Decision |
|---|---|
| (a) matches every case at the default tolerances, and the shared synthetic bin at Cadova's default segmentation is within 4 s CPU | (a) in production with the sphere count from the environment: `BinDesign.productionFillets = FilletSettings(construction: .exact)` |
| (a) matches, over 4 s at the default count, within 4 s at 45 segments | (a) in production with `segments: 45`, OpenSCAD's own count for `r_f2` at `$fa = 8`, `$fs = 0.25` (what the original renders with) |
| (a) over 4 s at 45 segments, (b) within 4 s | (b) in production: `FilletSettings(construction: .offset)`. References keep (a) (tests use `.matchingEnvironment`), and Task 6 adds one test bounding (b) against (a) on a whole bin with its measured symmetric difference recorded |
| both over 4 s | (a) with `segments: 45`; Task 8 lowers the compartment maximum until the 5 s rule holds (not below 6 per axis), and the report names it as a risk for the controller |
| (a) does not match a case and the cause cannot be fixed in this task | Stop and report to the controller with the numbers; do not start Task 3 |

Write the chosen value of `productionFillets` in the note. Task 6 puts it in `BinDesign`, and Task 8 re-checks it on real bins with the same table.

- [ ] **Step 8: Image.** The spike shapes are in the local frame (profile in XY, extruded along Z), so a plan view at z = 0 shows the profile with the tab notch: `python3 -I LiddedBin/Reference/tools/render_section.py --plan /tmp/sb/spike_tab.stl GridfinityRebuilt/Reference/stl/spike_tab.stl "$IMG/task2-spike_tab-plan-z0.png" 0 -4 -4 42 44 20 0` (run from `$WT`; `IMG="$WT/.superpowers/sdd/2026-11-21-standard-bin/images"`, created with `mkdir -p`). Read it; report whether any blue-only or orange-only pixels show.

- [ ] **Step 9: Commit** (controller). Files: `GridfinityRebuilt/Sources/GridfinityRebuilt/Minkowski.swift`, `Sources/GridfinityTestSupport/Timing.swift`, `Reference/reference.scad`, `Reference/generate.py`, `Reference/reference.json`, `Tests/GridfinityRebuiltTests/MinkowskiTests.swift`, `FilletSpikeTests.swift`, `docs/superpowers/notes/2026-11-21-bin-fillet-spike.md`. Message: `Add exact Minkowski fillets and record the fillet spike`.

---

### Task 3: Tab constants and cutter profiles

**Files:**
- Modify: `GridfinityRebuilt/Sources/GridfinityRebuilt/Dimensions.swift`
- Create: `GridfinityRebuilt/Sources/GridfinityRebuilt/CutterProfiles.swift`
- Modify: `Reference/reference.scad`, `Reference/generate.py`
- Test: `Tests/GridfinityRebuiltTests/CutterProfileTests.swift`

**Interfaces:**
- Consumes: `convexHull2D`, `clipped`, `offsetMitered`, `openSCADCirclePoints`, `HalfPlane` (Task 2).
- Produces (`public`, `extension Dimensions`):
  - stored constants `dTabh = 15.85` (`d_tabh`), `dTabw = 42.0` (`d_tabw`), `aTab = 36.0` (`a_tab`, degrees).
  - `func cutterProfile(height h: Double, length l: Double, scoop s: Double, binHeight dh: Double, segments: Int) -> [Vector2D]` (`profile_cutter`; counterclockwise, local u and v).
  - `func cutterTab(height h: Double, tab: Double, angle: Double) -> [Vector2D]` (`profile_cutter_tab`; empty when `tab <= 0`).
  - `func mainExtrusion(_ xlen: Double) -> ClosedRange<Double>?` (`transform_main`: `-(xlen - 2 rF2)/2 ... (xlen - 2 rF2)/2`; nil when not positive, as OpenSCAD's `linear_extrude` of a non-positive height is empty).
  - `func tabExtrusions(type: Int, xlen: Double, cut: Double) -> [ClosedRange<Double>]` (`transform_tab`).
- Source: utility lines 413 to 426 and 436 to 474; `standard.scad` lines 46 to 51.

- [ ] **Step 1: Reference cases** (`reference.scad`, before the marker):

```openscad
else if (case == "profile_cutter_scoop")    { $dh = 37; linear_extrude(1) profile_cutter(34.8, 79.95, 1); }
else if (case == "profile_cutter_short")    { $dh = 37; linear_extrude(1) profile_cutter(34.8, 19.7, 1); }
else if (case == "profile_cutter_noscoop")  { $dh = 37; linear_extrude(1) profile_cutter(34.8, 40, 0); }
else if (case == "profile_cutter_half")     { $dh = 37; linear_extrude(1) profile_cutter(34.8, 40, 0.5); }
else if (case == "profile_tab")             { linear_extrude(1) profile_cutter_tab(34.8, d_tabh, a_tab); }
else if (case == "profile_tab_lip")         { linear_extrude(1) profile_cutter_tab(34.8, d_wall2-d_wall+1.2, 45); }
else if (case == "transform_main_40")       { transform_main(40) square([10, 5]); }
else if (case == "transform_tab_left")      { transform_tab(-1, 81.6, d_wall2-d_wall-d_clear) square([10, 5]); }
else if (case == "transform_tab_center")    { transform_tab(0, 81.6, 0) square([10, 5]); }
else if (case == "transform_tab_right")     { transform_tab(1, 81.6, 0) square([10, 5]); }
```

and in `generate.py` the variant `"profile_cutter_fn45": ("profile_cutter_scoop", ["$fn=45"])` (a later `-D` wins, so the scoop circle has 45 fragments, not a multiple of 4). `profile_cutter_short` has `l - scoop - 2 r_f2 = -1.6`: no origin square, and the arc is clipped at x = 0 by the `square([-(l-scoop-2*r_f2), 2*h])`, which OpenSCAD makes only when its width is positive (a negative-size `square` is empty in OpenSCAD 2026.10; checked). Run `generate.py` for the 11 names.

- [ ] **Step 2: Failing tests** (`CutterProfileTests.swift`):

```swift
struct CutterProfileTests {
    let refs = ReferenceSet.containing()
    let d = Dimensions.standard

    func expectProfile(_ name: String, _ points: [Vector2D], segments: Int = 64,
                       sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await expectMatchesReference(name, Polygon(points).extruded(height: 1), references: refs,
                                         segments: segments, sourceLocation: sourceLocation)
    }

    func expectExtrusions(_ name: String, _ spans: [ClosedRange<Double>],
                          sourceLocation: SourceLocation = #_sourceLocation) async throws {
        let g = Union { for s in spans { Rectangle([10, 5]).extruded(height: s.upperBound - s.lowerBound).translated(z: s.lowerBound) } }
        try await expectMatchesReference(name, g, references: refs, sourceLocation: sourceLocation)
    }

    @Test func `tab constants match standard.scad`() {
        #expect(d.dTabh == 15.85 && d.dTabw == 42 && d.aTab == 36)
    }

    @Test func `scoop profile matches OpenSCAD`() async throws {
        try await expectProfile("profile_cutter_scoop", d.cutterProfile(height: 34.8, length: 79.95, scoop: 1, binHeight: 37, segments: 64))
    }
    @Test func `short profile clips the scoop at the back`() async throws {
        try await expectProfile("profile_cutter_short", d.cutterProfile(height: 34.8, length: 19.7, scoop: 1, binHeight: 37, segments: 64))
    }
    @Test func `profile without a scoop matches OpenSCAD`() async throws {
        try await expectProfile("profile_cutter_noscoop", d.cutterProfile(height: 34.8, length: 40, scoop: 0, binHeight: 37, segments: 64))
    }
    @Test func `half scoop matches OpenSCAD`() async throws {
        try await expectProfile("profile_cutter_half", d.cutterProfile(height: 34.8, length: 40, scoop: 0.5, binHeight: 37, segments: 64))
    }
    @Test func `scoop with 45 segments matches OpenSCAD`() async throws {
        try await expectProfile("profile_cutter_fn45", d.cutterProfile(height: 34.8, length: 79.95, scoop: 1, binHeight: 37, segments: 45), segments: 45)
    }
    @Test func `tab and lip triangles match OpenSCAD`() async throws {
        try await expectProfile("profile_tab", d.cutterTab(height: 34.8, tab: d.dTabh, angle: d.aTab))
        try await expectProfile("profile_tab_lip", d.cutterTab(height: 34.8, tab: d.dWall2 - d.dWall + 1.2, angle: 45))
        #expect(d.cutterTab(height: 34.8, tab: 0, angle: 45).isEmpty)
    }
    @Test func `extrusions match transform_main and transform_tab`() async throws {
        try await expectExtrusions("transform_main_40", [try #require(d.mainExtrusion(40))])
        try await expectExtrusions("transform_tab_left", d.tabExtrusions(type: -1, xlen: 81.6, cut: d.dWall2 - d.dWall - d.dClear))
        try await expectExtrusions("transform_tab_center", d.tabExtrusions(type: 0, xlen: 81.6, cut: 0))
        try await expectExtrusions("transform_tab_right", d.tabExtrusions(type: 1, xlen: 81.6, cut: 0))
        #expect(d.mainExtrusion(5) == nil)
    }
}
```

- [ ] **Step 3: Run, expect a build error.**

- [ ] **Step 4: Implement.** In `Dimensions.swift` add, after `hSlit`, the three tab constants with doc comments naming `d_tabh`, `d_tabw`, `a_tab`. `CutterProfiles.swift`:

```swift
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
        // square([-(l-scoop-2*r_f2), 2*h]) at (a, -1) exists only for a < 0 and removes x < 0
        if a < 0 { front = clipped(front, to: HalfPlane(normal: [-1, 0], offset: 0)) }
        // square([2*l, scoop]) at (0, h) removes y > h; it reaches the quarter only when scoop > h
        if scoop > h { front = clipped(front, to: HalfPlane(normal: [0, 1], offset: h)) }
        return convexHull2D(points + front).map { $0 + Vector2D(r, r) }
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
    /// `xlen - 2 r_f2` long and centered. Nil when that length is not positive.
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
```

- [ ] **Step 5: Run; expect PASS.** Mutations: `h - r / 2` to `h - r` in both top squares; `a > 0` to `a >= -1`; the `copy_mirror` span sign. Each must fail a test.

- [ ] **Step 6: Commit** (controller). Files: `Dimensions.swift`, `CutterProfiles.swift`, `Reference/reference.scad`, `generate.py`, `reference.json`, `CutterProfileTests.swift`. Message: `Add the tab constants and the compartment cutter profiles`.

---

### Task 4: The compartment cutter (block_cutter)

**Files:**
- Create: `GridfinityRebuilt/Sources/GridfinityRebuilt/BlockCutter.swift`
- Modify: `GridfinityRebuilt/Sources/GridfinityRebuilt/BinGeometry.swift` (the `fillets` setting)
- Modify: `Reference/reference.scad`, `Reference/generate.py` (cutter cases, raw variants)
- Test: `Tests/GridfinityRebuiltTests/BlockCutterTests.swift`

**Interfaces:**
- Consumes: `BinGeometry` (`gridX`, `gridY`, `height`, `lipStyle`, `dimensions`), Task 2's polytopes and `FilletedPieces`, Task 3's profiles.
- Produces:
  - `BinGeometry.fillets: FilletSettings` (stored, default `.matchingEnvironment`, a new last init parameter `fillets: FilletSettings = .matchingEnvironment`; existing callers are unaffected).
  - `public struct BlockCutter: Geometry3D` with `init(bin: BinGeometry, x: Double, y: Double, w: Double, h: Double, tab: Int, scoop: Double, filleted: Bool = true)`; `body` is the cutter in OpenSCAD's placement of `block_cutter` (centered in X, Y from `-ylen/2` to `ylen/2`, bottom at `hBase + hBot`); `filleted: false` gives the pieces without the Minkowski sums, for the raw references.
  - `BlockCutter.Frame` (internal): the derived values of `block_cutter` lines 306 to 327.
  - `func pieces(scoopSegments: Int) -> [(fillet: Int, pieces: [ConvexPolytope])]` (internal), the groups for `fillet_cutter(3)`, `(2)`, `(1)`, `(0)` in that order, in the local frame.
- Source: utility lines 304 to 434.

- [ ] **Step 1: Reference cases.** In `reference.scad` (each sets the special variables `block_cutter` reads):

```openscad
else if (case == "cutter_first_auto")      { $gxx = 2; $gyy = 1; $dh = 16; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 1, 1, 1, 1); }
else if (case == "cutter_last_full")       { $gxx = 3; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(2, 1, 1, 1, 0, 1); }
else if (case == "cutter_interior_none")   { $gxx = 3; $gyy = 3; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(1, 1, 1, 1, 5, 1); }
else if (case == "cutter_none_lastrow")    { $gxx = 1; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 1, 1, 1, 5, 1); }
else if (case == "cutter_partial_left")    { $gxx = 2; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 2, 2, 2, 1); }
else if (case == "cutter_partial_center")  { $gxx = 2; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 2, 2, 3, 1); }
else if (case == "cutter_partial_right")   { $gxx = 2; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 2, 2, 4, 1); }
else if (case == "cutter_auto_middle")     { $gxx = 6; $gyy = 1; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(2, 0, 2, 1, 1, 1); }
else if (case == "cutter_zsmall_noscoop")  { $gxx = 2; $gyy = 2; $dh = 9;  $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 1, 1, 1, 0); }
else if (case == "cutter_lipless_noscoop") { $gxx = 2; $gyy = 1; $dh = 16; $dh0 = 0; $style_lip = 1; block_cutter(0, 0, 1, 1, 1, 0); }
else if (case == "cutter_scoop05")         { $gxx = 1; $gyy = 1; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 1, 1, 1, 0.5); }
```

What each covers: `first_auto` the first column of a single row (`ycutfirst` and `ycutlast`, lip end cut, a tab too narrow to be partial); `last_full` the last column and row with a full tab; `interior_none` an interior compartment with no tab (nothing subtracted, `tab = 0`); `none_lastrow` style 5 in the back row (the 45 degree lip triangle); `partial_left`, `partial_center`, `partial_right` the three partial tabs with both end cuts (`xlen = 81.6`); `auto_middle` an automatic center tab with `copy_mirror` and no end cuts; `zsmall_noscoop` a 2 unit bin (Q26) without a scoop (the front lip triangle and `!s && ycutfirst`); `lipless_noscoop` Q23 and Q29; `scoop05` a half scoop.

Raw variants, without the Minkowski sums: `generate.py` writes `Reference/generated/utility-raw.scad`, a copy of `$OSC/gridfinity-rebuilt-utility.scad` with `fillet_cutter`'s body replaced (assert the text occurs exactly once; add a `replace_once` helper as the customizers' `generate.py` has):

```python
RAW_OLD = "    minkowski() {\n        children();\n        sphere(r = r_f2-t/1000);\n    }\n"
RAW_NEW = "    union() {\n        children();\n    }\n"
```

with `include <standard.scad>` made absolute, and `Reference/generated/reference-raw.scad`, a copy of `reference.scad` whose first line includes the raw utility instead. A table `RAW = {"cutter_partial_left_raw": "cutter_partial_left", "cutter_partial_center_raw": "cutter_partial_center", "cutter_last_full_raw": "cutter_last_full", "cutter_zsmall_noscoop_raw": "cutter_zsmall_noscoop"}` maps a case to the scad case it runs on the raw file. Run `generate.py` for the 15 names and record OpenSCAD's time.

- [ ] **Step 2: Failing tests** (`BlockCutterTests.swift`):

```swift
struct BlockCutterTests {
    let refs = ReferenceSet.containing()

    static func bin(_ gx: Double, _ gy: Double, _ dh: Double, lip: LipStyle = .regular) -> BinGeometry {
        BinGeometry(gridX: gx, gridY: gy, height: dh, lipStyle: lip)
    }

    func expectCutter(_ name: String, _ bin: BinGeometry, _ x: Double, _ y: Double, _ w: Double, _ h: Double,
                      tab: Int, scoop: Double, filleted: Bool = true,
                      sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await expectMatchesReference(
            name, BlockCutter(bin: bin, x: x, y: y, w: w, h: h, tab: tab, scoop: scoop, filleted: filleted),
            references: refs, sourceLocation: sourceLocation)
    }

    @Test func `derived values match block_cutter`() {
        let f = BlockCutter(bin: Self.bin(2, 2, 37), x: 0, y: 0, w: 2, h: 2, tab: 2, scoop: 1).frame
        #expect(abs(f.vCutLip - 1.646447) < 1e-6 && abs(f.vLenLip - 3.096447) < 1e-6)
        #expect(abs(f.vCutTab - 14.198344) < 1e-6)
        #expect(abs(f.xlen - 81.6) < 1e-9 && abs(f.ylen - 81.6) < 1e-9)
        #expect(f.partialTab && f.style == -1 && f.xcutfirst && f.xcutlast && !f.zsmall)
        let small = BlockCutter(bin: Self.bin(2, 2, 9), x: 0, y: 0, w: 1, h: 1, tab: 1, scoop: 0).frame
        #expect(small.zsmall && !small.partialTab)
    }

    @Test func `first compartment of a 2x1x3 bin`() async throws {
        try await expectCutter("cutter_first_auto", Self.bin(2, 1, 16), 0, 0, 1, 1, tab: 1, scoop: 1)
    }
    @Test func `last compartment with a full tab`() async throws {
        try await expectCutter("cutter_last_full", Self.bin(3, 2, 37), 2, 1, 1, 1, tab: 0, scoop: 1)
    }
    @Test func `interior compartment without a tab`() async throws {
        try await expectCutter("cutter_interior_none", Self.bin(3, 3, 37), 1, 1, 1, 1, tab: 5, scoop: 1)
    }
    @Test func `back row without a tab keeps the lip triangle`() async throws {
        try await expectCutter("cutter_none_lastrow", Self.bin(1, 2, 37), 0, 1, 1, 1, tab: 5, scoop: 1)
    }
    @Test(arguments: [(2, "cutter_partial_left"), (3, "cutter_partial_center"), (4, "cutter_partial_right")])
    func `partial tabs`(_ tab: Int, _ name: String) async throws {
        try await expectCutter(name, Self.bin(2, 2, 37), 0, 0, 2, 2, tab: tab, scoop: 1)
    }
    @Test func `automatic tab in a middle column`() async throws {
        try await expectCutter("cutter_auto_middle", Self.bin(6, 1, 37), 2, 0, 2, 1, tab: 1, scoop: 1)
    }
    @Test func `short bin without a scoop`() async throws {
        try await expectCutter("cutter_zsmall_noscoop", Self.bin(2, 2, 9), 0, 0, 1, 1, tab: 1, scoop: 0)
    }
    @Test func `lipless cutter without a scoop`() async throws {
        try await expectCutter("cutter_lipless_noscoop", Self.bin(2, 1, 16, lip: .removed), 0, 0, 1, 1, tab: 1, scoop: 0)
    }
    @Test func `half scoop`() async throws {
        try await expectCutter("cutter_scoop05", Self.bin(1, 1, 37), 0, 0, 1, 1, tab: 1, scoop: 0.5)
    }
    @Test func `pieces without fillets match the raw references`() async throws {
        try await expectCutter("cutter_partial_left_raw", Self.bin(2, 2, 37), 0, 0, 2, 2, tab: 2, scoop: 1, filleted: false)
        try await expectCutter("cutter_partial_center_raw", Self.bin(2, 2, 37), 0, 0, 2, 2, tab: 3, scoop: 1, filleted: false)
        try await expectCutter("cutter_last_full_raw", Self.bin(3, 2, 37), 2, 1, 1, 1, tab: 0, scoop: 1, filleted: false)
        try await expectCutter("cutter_zsmall_noscoop_raw", Self.bin(2, 2, 9), 0, 0, 1, 1, tab: 1, scoop: 0, filleted: false)
    }
    @Test func `fillet groups follow the branches`() {
        let partial = BlockCutter(bin: Self.bin(2, 2, 37), x: 0, y: 0, w: 2, h: 2, tab: 3, scoop: 1).pieces(scoopSegments: 64)
        #expect(partial.map(\.fillet) == [3, 2, 1, 0])
        #expect(partial[0].pieces.count >= 2)   // a center tab has a cutter on both sides
        let small = BlockCutter(bin: Self.bin(2, 2, 9), x: 0, y: 0, w: 1, h: 1, tab: 1, scoop: 0).pieces(scoopSegments: 64)
        #expect(small.map(\.fillet) == [1, 0])
    }
}
```

- [ ] **Step 3: Run, expect a build error.**

- [ ] **Step 4: Implement `BlockCutter.swift`**, a transcription of lines 304 to 411. `x == 0`, `y == 0` and `!s` are exact comparisons as in OpenSCAD.

```swift
import Cadova
import Foundation

/// Ports OpenSCAD `block_cutter(x, y, w, h, t, s)`: the cutter of one compartment `w` by `h`
/// cells at (`x`, `y`) of `bin`, with tab style `tab` (0 full, 1 auto, 2 left, 3 center, 4 right,
/// 5 none) and scoop weight `scoop`. Placed as `block_cutter` places it: centered in X, Y from
/// `-ylen/2` to `ylen/2`, its bottom at `hBase + hBot`. `cut` and `cutEqual` move it into the bin.
///
/// OpenSCAD builds four groups of pieces in a local frame (u: depth from the back, v: height,
/// w: along the width) and rounds each with `minkowski()` and a sphere of `r_f2 - t/1000`. Here
/// each group is a union of convex polytopes, and `FilletedPieces` makes the sum in the same
/// frame, with the sphere's poles on w as OpenSCAD's. `rotate([90, 0, -90])` then maps (u, v, w)
/// to world (-w, -u, v).
public struct BlockCutter: Geometry3D {
    public let bin: BinGeometry
    public let x: Double, y: Double, w: Double, h: Double
    public let tab: Int
    public let scoop: Double
    public let filleted: Bool
    @Environment(\.segmentation) private var segmentation

    public init(bin: BinGeometry, x: Double, y: Double, w: Double, h: Double, tab: Int, scoop: Double, filleted: Bool = true) {
        self.bin = bin; self.x = x; self.y = y; self.w = w; self.h = h
        self.tab = tab; self.scoop = scoop; self.filleted = filleted
    }

    /// The values `block_cutter` derives before building (lines 306 to 327).
    struct Frame {
        let vLenTab, vLenLip, vCutTab, vCutLip, vAngTab, vAngLip: Double
        let ycutfirst, ycutlast, xcutfirst, xcutlast, zsmall: Bool
        let ylen, xlen, height, extent, tabLength, tabAngle, cut: Double
        let style: Int
        let noTab: Bool
        /// The partial-tab branch: `!zsmall && xlen - d_tabw > 4 * r_f2 && t != 0 && t != 5`.
        let partialTab: Bool
    }

    var frame: Frame {
        let d = bin.dimensions
        let gx = bin.gridX, gy = bin.gridY
        let lipOn = bin.lipStyle == .regular                      // $style_lip == 0
        let vCutLip = d.dWall2 - d.dWall - d.dClear
        let vLenLip = d.dWall2 - d.dWall + 1.2
        let vCutTab = d.dTabh - (2 * d.rF1) / tan(d.aTab * .pi / 180)
        let ycutfirst = y == 0 && lipOn
        let ycutlast = abs(y + h - gy) < 0.001 && lipOn
        let xcutfirst = x == 0 && lipOn
        let xcutlast = abs(x + w - gx) < 0.001 && lipOn
        let zsmall = (bin.height + d.hBase) / 7 < 3
        let ylen = h * (gy * d.lGrid + d.dMagic) / gy - d.dDiv
        let xlen = w * (gx * d.lGrid + d.dMagic) / gx - d.dDiv
        let noTab = zsmall || tab == 5
        return Frame(
            vLenTab: d.dTabh, vLenLip: vLenLip, vCutTab: vCutTab, vCutLip: vCutLip, vAngTab: d.aTab, vAngLip: 45,
            ycutfirst: ycutfirst, ycutlast: ycutlast, xcutfirst: xcutfirst, xcutlast: xcutlast, zsmall: zsmall,
            ylen: ylen, xlen: xlen, height: bin.height,
            extent: abs(scoop) > 0 && ycutfirst ? d.dWall2 - d.dWall - d.dClear : 0,
            tabLength: noTab ? (ycutlast ? vLenLip : 0) : d.dTabh,
            tabAngle: noTab ? (ycutlast ? 45 : 0) : d.aTab,
            cut: noTab ? (ycutlast ? vCutLip : 0) : vCutTab,
            style: (tab > 1 && tab < 5) ? tab - 3 : (x == 0 ? -1 : xcutlast ? 1 : 0),
            noTab: noTab,
            partialTab: !zsmall && xlen - d.dTabw > 4 * d.rF2 && tab != 0 && tab != 5
        )
    }

    /// The groups `fillet_cutter(3)`, `(2)`, `(1)`, `(0)`, in the local frame. Groups 3 and 2 exist
    /// only for a partial tab.
    func pieces(scoopSegments n: Int) -> [(fillet: Int, pieces: [ConvexPolytope])] {
        let d = bin.dimensions
        let f = frame
        let H = f.height - d.hBot                                  // height - h_bot
        let r = d.rF2
        func profile(_ l: Double, shift: Double = 0) -> [Vector2D] {
            d.cutterProfile(height: H, length: l, scoop: scoop, binHeight: f.height, segments: n)
                .map { $0 + Vector2D(shift, 0) }
        }
        func prisms(_ outline: [Vector2D], _ spans: [ClosedRange<Double>]) -> [ConvexPolytope] {
            spans.map { ConvexPolytope.prism(outline, z: $0) }.filter { !$0.isDegenerate }
        }
        func minus(_ pieces: [ConvexPolytope], _ cut: [HalfSpace]) -> [ConvexPolytope] {
            pieces.flatMap { $0.subtracting(halfSpaces: cut) }
        }
        let lipTriangle = d.cutterTab(height: H, tab: f.vLenLip, angle: f.vAngLip)
        /// `translate([du, 0, dw]) rotate([0, ±90, 0]) transform_main(2 * ylen) profile_cutter_tab(h, v_len_lip, 45)`.
        /// rotate([0, 90, 0]) maps (x, y, z) to (z, y, -x); rotate([0, -90, 0]) to (-z, y, x).
        func lipEndCut(positive: Bool, du: Double, dw: Double) -> [HalfSpace] {
            guard let span = d.mainExtrusion(2 * f.ylen) else { return [] }
            let prism = ConvexPolytope.prism(lipTriangle, z: span)
            let turned = positive
                ? prism.mapped({ Vector3D($0.z, $0.y, -$0.x) }, translation: Vector3D(du, 0, dw))
                : prism.mapped({ Vector3D(-$0.z, $0.y, $0.x) }, translation: Vector3D(du, 0, dw))
            return turned.halfSpaces
        }
        var groups: [(fillet: Int, pieces: [ConvexPolytope])] = []

        if f.partialTab {
            let tabCut = (f.xcutfirst && f.style == -1) || (f.xcutlast && f.style == 1) ? f.vCutLip : 0
            let spans = d.tabExtrusions(type: f.style, xlen: f.xlen, cut: tabCut)
            let end = f.xlen / 2 - r
            // fillet_cutter(3): the back half beside the tab, minus the end slots
            var p3 = prisms(profile(f.ylen / 2, shift: f.ycutlast ? f.vCutLip : 0), spans)
            if f.xcutfirst {
                p3 = minus(p3, ConvexPolytope.box(x: 0...f.ylen, y: 0...f.height, z: (end - f.vCutLip)...(end + f.vCutLip)).halfSpaces)
            }
            if f.xcutlast {
                p3 = minus(p3, ConvexPolytope.box(x: 0...f.ylen, y: 0...f.height, z: (-end - f.vCutLip)...(-end + f.vCutLip)).halfSpaces)
            }
            groups.append((3, p3))
            // fillet_cutter(2): the cutter inside the tab triangle beside the tab, minus the lip cuts
            let tabRegion = ConvexPolytope.columnHalfSpaces(d.cutterTab(height: H, tab: f.vLenTab, angle: f.vAngTab))
            var p2 = prisms(profile(f.ylen - f.extent), spans).compactMap { $0.intersecting(halfSpaces: tabRegion) }
            if f.ycutlast { p2 = minus(p2, ConvexPolytope.columnHalfSpaces(lipTriangle)) }
            if f.xcutfirst { p2 = minus(p2, lipEndCut(positive: true, du: f.ylen / 2, dw: f.xlen / 2)) }
            if f.xcutlast { p2 = minus(p2, lipEndCut(positive: false, du: f.ylen / 2, dw: -f.xlen / 2)) }
            groups.append((2, p2))
        }

        // fillet_cutter(1): under the tab, shortened at lip ends
        let mainLength = f.xlen - (f.xcutfirst ? f.vCutLip : 0) - (f.xcutlast ? f.vCutLip : 0)
        let shift = (f.xcutlast ? f.vCutLip / 2 : 0) + (f.xcutfirst ? -f.vCutLip / 2 : 0)
        let l1 = f.ylen - f.extent - f.cut - (scoop == 0 && f.ycutfirst ? f.vCutLip : 0)
        let span1 = d.mainExtrusion(mainLength).map { [($0.lowerBound + shift)...($0.upperBound + shift)] } ?? []
        groups.append((1, prisms(profile(l1, shift: f.cut), span1)))

        // fillet_cutter(0): the main cutter
        var p0 = prisms(profile(f.ylen - f.extent), d.mainExtrusion(f.xlen).map { [$0] } ?? [])
        if !(f.noTab && !f.ycutlast) {
            p0 = minus(p0, ConvexPolytope.columnHalfSpaces(d.cutterTab(height: H, tab: f.tabLength, angle: f.tabAngle)))
        }
        if !(abs(scoop) > 0) && y == 0 {
            // translate([ylen - extent, 0, 0]) mirror([1, 0, 0]) of the lip triangle (Q23: y == 0, not ycutfirst)
            p0 = minus(p0, ConvexPolytope.columnHalfSpaces(lipTriangle.map { Vector2D(f.ylen - f.extent - $0.x, $0.y) }))
        }
        if f.xcutfirst { p0 = minus(p0, lipEndCut(positive: true, du: f.ylen / 2 + 0.001, dw: f.xlen / 2 + 0.001)) }
        if f.xcutlast { p0 = minus(p0, lipEndCut(positive: false, du: f.ylen / 2 + 0.001, dw: -f.xlen / 2 + 0.001)) }
        groups.append((0, p0))
        return groups
    }

    public var body: any Geometry3D {
        let d = bin.dimensions
        let f = frame
        let scoopRadius = max(scoop * f.height / 2 - d.rF2, 0)
        let groups = pieces(scoopSegments: segmentation.segmentCount(circleRadius: max(scoopRadius, 0.001)))
        let filleted = self.filleted, settings = bin.fillets
        return Union {
            for g in groups {
                if filleted {
                    FilletedPieces(pieces: g.pieces, radius: d.rF2 - Double(g.fillet) / 1000, settings: settings)
                } else {
                    Union { for p in g.pieces { p.vertices.convexHull() } }
                }
            }
        }
        .rotated(x: 90°, z: -90°)
        .translated(y: f.ylen / 2, z: d.hBase + d.hBot)
    }
}
```

Fidelity notes for the implementer: `ConvexPolytope.box(x:y:z:)` here takes u, v, w as x, y, z (the cube `[ylen, height, 2 * v_cut_lip]` of lines 340 and 344 spans u 0 to `ylen` and v 0 to `$dh`, not `height - h_bot`); `profile_cutter_tab` in group 2 uses `v_len_tab` and `v_ang_tab`, not `tab` and `ang`; the `+ 0.001` appears only in group 0 (Q24). Confirm `rotated(x:y:z:)` applies X first, then Z (Cadova's doc comment says "first X, then Y, then Z", which is OpenSCAD's order).

`BinGeometry.swift`: add `public var fillets: FilletSettings` and the init parameter `fillets: FilletSettings = .matchingEnvironment` after `dimensions`.

- [ ] **Step 5: Run; expect PASS.** Investigate a failing case in this order: its raw variant (decomposition), then the groups one at a time (export a single group's sum and compare with a scratch OpenSCAD file that keeps only that `fillet_cutter`). Mutations (restore exactly): `4 * d.rF2` to `3 * d.rF2` (`cutter_auto_middle` or a partial case fails); the `+ 0.001` of group 0's `du` to `0`; `Double(g.fillet) / 1000` to `0` (all four radii `r_f2`); the auto style `x == 0 ? -1` to `x == 0 ? 1`. Each must fail a test. Report the symmetric difference of every case.

- [ ] **Step 6: Images.** Section of `cutter_partial_left` at x = -30 (through the tab: a left tab is at world -X, where `x == 0`) and x = 30 (beside the tab, through groups 3 and 2), horizontal axis y from -42 to 42, z from 6 to 48; plan view (`--plan`) of `cutter_partial_center` at z = 38 (the tab gap in the middle). Read them; describe the tab, the lip cuts and the scoop.

- [ ] **Step 7: Commit** (controller). Files: `BlockCutter.swift`, `BinGeometry.swift`, `Reference/reference.scad`, `generate.py`, `reference.json`, `BlockCutterTests.swift`. Message: `Port the compartment cutter with exact fillets`.

---

### Task 5: Compartments and cylinders in the bin shell (cut, cutEqual, cutCylinders)

**Files:**
- Create: `GridfinityRebuilt/Sources/GridfinityRebuilt/BinCutters.swift`
- Modify: `Reference/reference.scad`, `generate.py`
- Test: `Tests/GridfinityRebuiltTests/BinCutTests.swift`

**Interfaces:**
- Consumes: `BinGeometry.placed(x:y:w:h:_:)`, `BinGeometry.shell(cutting:cornerSegments:)`, `BlockCutter`, `roundedRectangle`, `patternLinear(x:y:spacingX:spacingY:_:)` (Double), `clamp`.
- Produces (`public`, `extension BinGeometry`):
  - `func cut(x: Double, y: Double, w: Double = 1, h: Double = 1, tab: Int = 1, scoop: Double = 1) -> any Geometry3D` (`cut`, lines 92 to 96).
  - `func cutEqual(countX: Int, countY: Int, tab: Int = 1, scoop: Double = 1) -> any Geometry3D` (`cutEqual`, lines 19 to 23; counts at least 1, a precondition).
  - `func cutCylinders(countX: Int, countY: Int, diameter: Double, cylinderHeight: Double, depth: Double, orientation: Int) -> any Geometry3D` (`cutCylinders`, lines 34 to 56; orientation 0 along X, 1 along Y, 2 vertical).

How the shell maps: `gridfinityInit(gx, gy, h, h0, l, sl) { children }` is `difference() { block_bottom(h0 == 0 ? $dh - 0.1 : h0, gx, gy, l); children(); }` plus `block_wall`, which is `BinGeometry(gridX:gridY:height:internalHeight:lipStyle:).shell(cutting: children)`: `bottom(cutting:)` subtracts `cutting` from the bottom block only, and the wall is added afterwards, so cutters never cut the wall (Q27).

- [ ] **Step 1: Reference cases** (`reference.scad`; `height(3)` is 16 and `height(6)` is 37):

```openscad
else if (case == "init_cutequal_2x1x3")      { gridfinityInit(2, 1, height(3), 0) cutEqual(2, 1, 1, 1); }
else if (case == "init_cutequal_3x2x6_tab0") { gridfinityInit(3, 2, height(6), 0) cutEqual(3, 2, 0, 0); }
else if (case == "init_cutequal_lipless")    { gridfinityInit(2, 1, height(3), 0, l_grid, 1) cutEqual(2, 1, 1, 1); }
else if (case == "init_cut_clamped")         { gridfinityInit(2, 1, height(3), 0) cut(-0.5, 0, 5, 1, 5, 1); }
else if (case == "init_cyl_x")               { gridfinityInit(2, 1, height(6), 0) cutCylinders(2, 1, 12, 10, 1, 0); }
else if (case == "init_cyl_y")               { gridfinityInit(1, 2, height(6), 0) cutCylinders(1, 3, 8, 15, 2, 1); }
else if (case == "init_cyl_z")               { gridfinityInit(2, 2, height(6), 0) cutCylinders(3, 2, 10, 5, 2, 2); }
else if (case == "init_cyl_internal")        { gridfinityInit(2, 2, height(6), 12) cutCylinders(2, 2, 10, 3, 1, 2); }
```

`init_cut_clamped` checks `cut`'s clamping (`clp(w, 0, $gxx - x)` uses the unclamped `x`, so the width becomes 2.5); `init_cyl_internal` checks that cylinders follow the internal block top (`cut_move` uses `$dh0`). Run `generate.py` for the 8 names.

- [ ] **Step 2: Failing tests** (`BinCutTests.swift`), all with `cornerSegments: 16` on the shell:

```swift
struct BinCutTests {
    let refs = ReferenceSet.containing()
    let d = Dimensions.standard

    func expectShell(_ name: String, _ bin: BinGeometry, _ cutting: any Geometry3D,
                     sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await expectMatchesReference(name, bin.shell(cutting: cutting, cornerSegments: 16),
                                         references: refs, sourceLocation: sourceLocation)
    }

    @Test func `equal compartments in a 2x1x3 bin`() async throws {
        let bin = BinGeometry(gridX: 2, gridY: 1, height: d.binHeight(3))
        try await expectShell("init_cutequal_2x1x3", bin, bin.cutEqual(countX: 2, countY: 1, tab: 1, scoop: 1))
    }
    @Test func `full tabs without scoops in a 3x2x6 bin`() async throws {
        let bin = BinGeometry(gridX: 3, gridY: 2, height: d.binHeight(6))
        try await expectShell("init_cutequal_3x2x6_tab0", bin, bin.cutEqual(countX: 3, countY: 2, tab: 0, scoop: 0))
    }
    @Test func `lipless compartments`() async throws {
        let bin = BinGeometry(gridX: 2, gridY: 1, height: d.binHeight(3), lipStyle: .removed)
        try await expectShell("init_cutequal_lipless", bin, bin.cutEqual(countX: 2, countY: 1))
    }
    @Test func `cut clamps like clp`() async throws {
        let bin = BinGeometry(gridX: 2, gridY: 1, height: d.binHeight(3))
        try await expectShell("init_cut_clamped", bin, bin.cut(x: -0.5, y: 0, w: 5, h: 1, tab: 5, scoop: 1))
    }
    @Test func `cylinders along X, Y and Z`() async throws {
        let x = BinGeometry(gridX: 2, gridY: 1, height: d.binHeight(6))
        try await expectShell("init_cyl_x", x, x.cutCylinders(countX: 2, countY: 1, diameter: 12, cylinderHeight: 10, depth: 1, orientation: 0))
        let y = BinGeometry(gridX: 1, gridY: 2, height: d.binHeight(6))
        try await expectShell("init_cyl_y", y, y.cutCylinders(countX: 1, countY: 3, diameter: 8, cylinderHeight: 15, depth: 2, orientation: 1))
        let z = BinGeometry(gridX: 2, gridY: 2, height: d.binHeight(6))
        try await expectShell("init_cyl_z", z, z.cutCylinders(countX: 3, countY: 2, diameter: 10, cylinderHeight: 5, depth: 2, orientation: 2))
    }
    @Test func `cylinders follow the internal block height`() async throws {
        let bin = BinGeometry(gridX: 2, gridY: 2, height: d.binHeight(6), internalHeight: 12)
        try await expectShell("init_cyl_internal", bin, bin.cutCylinders(countX: 2, countY: 2, diameter: 10, cylinderHeight: 3, depth: 1, orientation: 2))
    }
}
```

- [ ] **Step 3: Run, expect a build error.**

- [ ] **Step 4: Implement `BinCutters.swift`.**

```swift
import Cadova
import Foundation

extension BinGeometry {
    /// Ports OpenSCAD `cut(x, y, w, h, t, s)`: one compartment cutter at (x, y), w by h cells, in the
    /// bin's placement. The values are clamped as `clp` does; the width and depth clamp against the
    /// unclamped `x` and `y`, as in OpenSCAD.
    public func cut(x: Double, y: Double, w: Double = 1, h: Double = 1, tab: Int = 1, scoop: Double = 1) -> any Geometry3D {
        let cutter = BlockCutter(
            bin: self,
            x: clamp(x, 0, gridX), y: clamp(y, 0, gridY),
            w: clamp(w, 0, gridX - x), h: clamp(h, 0, gridY - y),
            tab: tab, scoop: scoop
        )
        return placed(x: x, y: y, w: w, h: h, cutter).translated(z: -height - dimensions.hBase)
    }

    /// Ports OpenSCAD `cutEqual(n_divx, n_divy, style_tab, scoop_weight)`: `countX` by `countY` equal compartments.
    public func cutEqual(countX nx: Int, countY ny: Int, tab: Int = 1, scoop: Double = 1) -> any Geometry3D {
        precondition(nx >= 1 && ny >= 1, "cutEqual needs at least one compartment per axis")
        return Union {
            for i in 1...nx {
                for j in 1...ny {
                    cut(x: Double(i - 1) * gridX / Double(nx), y: Double(j - 1) * gridY / Double(ny),
                        w: gridX / Double(nx), h: gridY / Double(ny), tab: tab, scoop: scoop)
                }
            }
        }
    }

    /// Ports OpenSCAD `cutCylinders`: a recess `depth` deep over the interior and a `countX` by
    /// `countY` grid of cylinders, `diameter` wide and `2 * cylinderHeight` long, centered on the
    /// recess floor. `orientation` 0 lays them along X, 1 along Y, 2 stands them up.
    public func cutCylinders(countX nx: Int, countY ny: Int, diameter: Double, cylinderHeight ch: Double,
                             depth: Double, orientation: Int) -> any Geometry3D {
        let d = dimensions
        let gridXmm = gridX * d.lGrid, gridYmm = gridY * d.lGrid
        let cylinder = Cylinder(radius: diameter / 2, height: ch * 2).aligned(at: .centerZ)
        let turned: any Geometry3D = switch orientation {
        case 0: cylinder.rotated(y: 90°)
        case 1: cylinder.rotated(x: 90°)
        default: cylinder
        }
        return placed(x: 0, y: 0, w: gridX, h: gridY, Union {
            if depth > 0 {
                roundedRectangle(length: gridXmm - d.dWall * 2, width: gridYmm - d.dWall * 2, height: depth * 2, radius: d.rBase)
            }
            patternLinear(x: Double(nx), y: Double(ny), spacingX: (gridXmm - 2) / Double(nx), spacingY: (gridYmm - 2) / Double(ny), turned)
        }
        .translated(z: -depth))
    }
}
```

`depth > 0` skips OpenSCAD's zero-height `linear_extrude` (which is empty). Confirm `Cylinder(radius:height:)` and `.aligned(at: .centerZ)` (both used in `BlockBaseHole.swift`).

- [ ] **Step 5: Run; expect PASS.** Then run the `LiddedBin` tests (`swift test --skip-update` in `LiddedBin/`), which depend on `BinGeometry`: same count as Task 1. Mutations: `-height - dimensions.hBase` to `-height`; `(gridXmm - 2)` to `(gridXmm - 4)`; `rotated(y: 90°)` to `rotated(x: 90°)` for orientation 0. Each must fail a test.

- [ ] **Step 6: Image.** Section of `init_cyl_x` at y = 0 (through the cylinder axes) in plan or side view, and of `init_cutequal_2x1x3` at x = -21 (through the first compartment: tab, scoop, lip relief). Read them; describe.

- [ ] **Step 7: Commit** (controller). Files: `BinCutters.swift`, `Reference/reference.scad`, `generate.py`, `reference.json`, `BinCutTests.swift`. Message: `Add cut, cutEqual and cutCylinders to the bin shell`.

---

### Task 6: Bin configuration and design, with whole-bin references

**Files:**
- Create: `GridfinityCustomizers/Sources/GridfinityModels/BinConfiguration.swift`, `BinDesign.swift`
- Modify: `GridfinityCustomizers/Reference/generate.py` (bin cases, the lip patch)
- Test: `GridfinityCustomizers/Tests/GridfinityModelsTests/BinTests.swift`

**Interfaces:**
- Consumes: `Dimensions.binHeight`, `BinGeometry` (`shell`, `cutEqual`, `cutCylinders`, `fillets`), `Dimensions.gridfinityBase`, `HeightMode`, `LipStyle`, `FilletSettings`.
- Produces (`public`):
  - `enum BinInterior: String, CaseIterable { case compartments, cylinders, solid }`
  - `enum TabStyle: Int, CaseIterable { case full = 0, auto, left, center, right, none }` (`style_tab`)
  - `enum BinHoleStyle: Int, CaseIterable { case none = 0, magnet, magnetAndScrew, magnetAndScrewSlit, refined }` (the bin's `style_hole`, Q12)
  - `enum CylinderOrientation: Int, CaseIterable { case x = 0, y, z }` (`c_orientation`)
  - `enum BaseDivision: Int, CaseIterable { case auto = 0, one, two, three, four }` (`div_base_x`, `div_base_y`)
  - `struct BinConfiguration: Sendable` with the fields below and `static var openSCADOriginal: BinConfiguration`.
  - `struct BinDesign: Sendable` with `init(_:)`, `storageHeight`, `topHeight`, `width`, `depth`, `tabsPossible`, `bin(fillets:)`, `interiorCut(fillets:)`, `geometry(cornerSegments:fillets:)`, `productionGeometry()`, `static let productionFillets: FilletSettings`.

`BinConfiguration` (defaults are `gridfinity-rebuilt-bins.scad`'s, so the default is the original's solid 3x2x6 bin):

```swift
public struct BinConfiguration: Sendable {
    /// gridx, gridy: the size in grid cells (half cells allowed).
    public var gridX = 3.0
    public var gridY = 2.0
    /// gridz, read as `heightMode` says (gridz_define).
    public var gridZ = 6.0
    public var heightMode: HeightMode = .units
    /// enable_zsnap
    public var snapHeight = false
    /// style_lip
    public var lipStyle: LipStyle = .regular
    /// Compartments (divx, divy above 0), cylinders (cdivx, cdivy above 0) or solid.
    public var interior: BinInterior = .solid
    /// divx, divy
    public var compartmentsX = 1
    public var compartmentsY = 1
    /// style_tab
    public var tabStyle: TabStyle = .auto
    /// scoop
    public var scoop = 1.0
    /// cdivx, cdivy
    public var cylindersX = 1
    public var cylindersY = 1
    /// cd, ch, c_depth, c_orientation
    public var cylinderDiameter = 10.0
    public var cylinderHeight = 1.0
    public var cylinderDepth = 1.0
    public var cylinderOrientation: CylinderOrientation = .z
    /// height_internal: the internal block height in mm; 0 uses the default.
    public var internalHeight = 0.0
    /// style_hole, only_corners
    public var holeStyle: BinHoleStyle = .refined
    public var onlyCorners = false
    /// div_base_x, div_base_y
    public var baseDivisionX: BaseDivision = .auto
    public var baseDivisionY: BaseDivision = .auto
    /// Whether the wall and the cutters follow `lipStyle`. gridfinity-rebuilt-bins.scad does not pass
    /// `style_lip` to `gridfinityInit`, so in the original only the height follows it and the lip
    /// always stays (Q21). The port removes the lip as the style says; `openSCADOriginal` turns this off.
    public var lipStyleShapesWall = true

    public init() {}

    /// The defaults with `lipStyleShapesWall` off: the bin exactly as gridfinity-rebuilt-bins.scad builds it.
    public static var openSCADOriginal: BinConfiguration {
        var c = BinConfiguration()
        c.lipStyleShapesWall = false
        return c
    }
}
```

`BinDesign` (port of `gridfinity-rebuilt-bins.scad` lines 87 to 100):

```swift
public struct BinDesign: Sendable {
    public let configuration: BinConfiguration
    let d = Dimensions.standard
    public init(_ configuration: BinConfiguration) { self.configuration = configuration }
    var c: BinConfiguration { configuration }

    /// The fillet construction the page uses, chosen by the fillet spike
    /// (docs/superpowers/notes/2026-11-21-bin-fillet-spike.md) and re-checked by the benchmark.
    public static let productionFillets = FilletSettings(/* the spike's decision */)

    /// `$dh`: `height(gridz, gridz_define, style_lip, enable_zsnap)`.
    public var storageHeight: Double { d.binHeight(c.gridZ, mode: c.heightMode, lip: c.lipStyle, snap: c.snapHeight) }
    /// The lip style the wall and the cutters see (`$style_lip`).
    var wallLipStyle: LipStyle { c.lipStyleShapesWall ? c.lipStyle : .regular }
    /// The top of the bin: the wall's top, plus the lip when the wall has one.
    public var topHeight: Double { storageHeight + d.hBase + (wallLipStyle == .regular ? d.hLip : 0) }
    /// The outside size in mm (`gx * l_grid - 0.5`).
    public var width: Double { c.gridX * d.lGrid - 0.5 }
    public var depth: Double { c.gridY * d.lGrid - 0.5 }
    /// Tabs exist only when `($dh + h_base) / 7 >= 3` (`zsmall` false, Q26).
    public var tabsPossible: Bool { (storageHeight + d.hBase) / 7 >= 3 }

    public func bin(fillets: FilletSettings = .matchingEnvironment) -> BinGeometry {
        BinGeometry(gridX: c.gridX, gridY: c.gridY, height: storageHeight, internalHeight: c.internalHeight,
                    lipStyle: wallLipStyle, dimensions: d, fillets: fillets)
    }

    /// The children of `gridfinityInit`: nil for the solid interior.
    public func interiorCut(fillets: FilletSettings = .matchingEnvironment) -> (any Geometry3D)? {
        let geometry = self.bin(fillets: fillets)
        switch c.interior {
        case .compartments:
            return geometry.cutEqual(countX: c.compartmentsX, countY: c.compartmentsY, tab: c.tabStyle.rawValue, scoop: c.scoop)
        case .cylinders:
            return geometry.cutCylinders(countX: c.cylindersX, countY: c.cylindersY, diameter: c.cylinderDiameter,
                                    cylinderHeight: c.cylinderHeight, depth: c.cylinderDepth,
                                    orientation: c.cylinderOrientation.rawValue)
        case .solid:
            return nil
        }
    }

    /// The bin in OpenSCAD's placement (feet at z = 0). `cornerSegments` 16 matches `$fn = 64` references.
    public func geometry(cornerSegments: Int? = nil, fillets: FilletSettings = .matchingEnvironment) -> any Geometry3D {
        Union {
            bin(fillets: fillets).shell(cutting: interiorCut(fillets: fillets), cornerSegments: cornerSegments)
            d.gridfinityBase(
                gridX: c.gridX, gridY: c.gridY, length: d.lGrid,
                divisionX: Double(c.baseDivisionX.rawValue), divisionY: Double(c.baseDivisionY.rawValue),
                styleHole: c.holeStyle.rawValue, onlyCorners: c.onlyCorners
            )
        }
    }

    /// The geometry the page builds and downloads.
    public func productionGeometry() -> any Geometry3D { geometry(fillets: Self.productionFillets) }
}
```

- [ ] **Step 1: Reference cases** in `GridfinityCustomizers/Reference/generate.py`. Extend `BIN_CASES` (defines are `-D NAME=VALUE`; the file's defaults apply otherwise: 3x2x6, `style_hole = 4`, `style_tab = 1`, `scoop = 1`):

| Case | Defines | Covers |
|---|---|---|
| `bins_default` | (none) | solid 3x2x6, refined holes |
| `bins_1x1x3_holes1` | `gridx=1 gridy=1 gridz=3 style_hole=1` | magnet holes |
| `bins_1x1x3_holes3` | `gridx=1 gridy=1 gridz=3 style_hole=3` | slit holes |
| `bins_2x1x3_div2x1` | `gridx=2 gridy=1 gridz=3 divx=2 divy=1 style_hole=0` | basic compartments, auto tab, scoop |
| `bins_3x2x6_div3x2_full` | `divx=3 divy=2 style_tab=0 style_hole=0` | full tabs, interior column |
| `bins_2x2x6_div1x1_tab2` to `_tab5` | `gridx=2 gridy=2 divx=1 divy=1 style_tab=N style_hole=0` (N = 2, 3, 4, 5) | partial tab alignment, none |
| `bins_6x1x6_div3x1_auto` | `gridx=6 gridy=1 divx=3 divy=1 style_hole=0` | auto left, center, right partial tabs |
| `bins_2x2x2_div2x2` | `gridx=2 gridy=2 gridz=2 divx=2 divy=2 style_hole=0` | `zsmall` (Q26) |
| `bins_noscoop` | `gridx=2 gridy=1 gridz=3 divx=2 divy=1 scoop=0 style_hole=0` | front lip triangle |
| `bins_scoop05_zsnap` | `gridx=2 gridy=2 divx=2 divy=2 scoop=0.5 gridz_define=1 gridz=20 enable_zsnap=true style_hole=0` | scoop scaling, internal mm, snap |
| `bins_lip1_mode2` | `gridx=2 gridy=1 divx=2 divy=1 style_lip=1 gridz_define=2 gridz=40 style_hole=0` | Q2, Q21 original (top 40.0, lip kept) |
| `bins_lip2_mode2` | same with `style_lip=2` | Q2, Q21 original (top 47.096) |
| `bins_lip1_mode2_fixed` | as `bins_lip1_mode2`, patched file | Q21 port (top 36.452, no lip) |
| `bins_lip2_mode2_fixed` | as `bins_lip2_mode2`, patched file | Q21 port (top 43.548) |
| `bins_lip0_patched` | `gridx=2 gridy=1 gridz=3 divx=2 divy=1 style_hole=0`, patched file | the patch changes nothing at lip 0 |
| `bins_1x1x6_div4x4` | `gridx=1 gridy=1 divx=4 divy=4 style_hole=0` | 4 compartments per cell (Q28) |
| `bins_half_0_5` | `gridx=0.5 gridy=1 gridz=3 divx=1 divy=1 style_hole=0` | half-cell width |
| `bins_corners_half` | `gridx=1.5 gridy=1 style_hole=2 only_corners=true divx=1 divy=1` | auto sub-division, fractional pattern, corners (Q7) |
| `bins_corners_refined` | `gridx=2 gridy=2 gridz=3 style_hole=4 only_corners=true` | Q6 |
| `bins_corners_style0` | `gridx=1 gridy=1 gridz=3 style_hole=0 only_corners=true` | Q22 |
| `bins_divbase2_holes` | `gridx=1 gridy=1 gridz=3 div_base_x=2 div_base_y=2 style_hole=1` | Q4 |
| `bins_divbase2_noholes` | same with `style_hole=0` | Q4 comparison |
| `bins_cyl_x` | `gridx=2 gridy=1 cdivx=2 cdivy=1 cd=12 ch=10 c_depth=1 c_orientation=0 style_hole=0` | cylinders along X |
| `bins_cyl_z` | `gridx=2 gridy=2 cdivx=3 cdivy=2 cd=10 ch=5 c_depth=2 c_orientation=2 style_hole=0` | vertical cylinders |
| `bins_internal_div` | `divx=2 divy=2 height_internal=10 style_hole=0` | Q3 |
| `bins_internal_solid` | `height_internal=10 style_hole=0` | internal block height, solid |

The patched file: `lipfix_scad()` writes `Reference/generated/bins-lipfix.scad`, the bins source with `replace_once(text, "height_internal) {", "height_internal, l_grid, style_lip) {")` (line 88; the text occurs once) and its `include <gridfinity-rebuilt-utility.scad>` made absolute; `LIPFIX_CASES = {"bins_lip1_mode2_fixed", "bins_lip2_mode2_fixed", "bins_lip0_patched"}` run on it. Run all bin cases; record each OpenSCAD time and check the tops quoted above in `reference.json`.

- [ ] **Step 2: Failing tests** (`BinTests.swift`). The configuration of each case equals its effective defines. Most cases have a regular lip, where `lipStyleShapesWall` makes no difference; the unpatched lip cases use `openSCADOriginal`.

```swift
struct BinTests {
    let refs = ReferenceSet.containing()

    static func bin(_ gx: Double, _ gy: Double, _ gz: Double = 6, _ base: BinConfiguration = BinConfiguration(),
                    configure: (inout BinConfiguration) -> Void = { _ in }) -> BinConfiguration {
        var c = base
        c.gridX = gx; c.gridY = gy; c.gridZ = gz
        configure(&c)
        return c
    }
    static func compartments(_ x: Int, _ y: Int) -> (inout BinConfiguration) -> Void {
        { $0.interior = .compartments; $0.compartmentsX = x; $0.compartmentsY = y; $0.holeStyle = .none }
    }

    func expectBin(_ name: String, _ c: BinConfiguration, symmetricDifferenceTolerance: Double? = defaultSymmetricDifferenceTolerance,
                   sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await expectMatchesReference(name, BinDesign(c).geometry(cornerSegments: 16), references: refs,
                                         symmetricDifferenceTolerance: symmetricDifferenceTolerance, sourceLocation: sourceLocation)
    }

    @Test func `the default is the original's solid bin with refined holes`() async throws {
        try await expectBin("bins_default", BinConfiguration())
    }
    @Test func `magnet and slit holes`() async throws {
        try await expectBin("bins_1x1x3_holes1", Self.bin(1, 1, 3) { $0.holeStyle = .magnet })
        try await expectBin("bins_1x1x3_holes3", Self.bin(1, 1, 3) { $0.holeStyle = .magnetAndScrewSlit })
    }
    @Test func `two compartments in a 2x1x3 bin`() async throws {
        try await expectBin("bins_2x1x3_div2x1", Self.bin(2, 1, 3, configure: Self.compartments(2, 1)))
    }
    @Test(arguments: [(TabStyle.left, "bins_2x2x6_div1x1_tab2"), (.center, "bins_2x2x6_div1x1_tab3"),
                      (.right, "bins_2x2x6_div1x1_tab4"), (.none, "bins_2x2x6_div1x1_tab5")])
    func `tab styles of a single 2x2 compartment`(_ tab: TabStyle, _ name: String) async throws {
        try await expectBin(name, Self.bin(2, 2) { Self.compartments(1, 1)(&$0); $0.tabStyle = tab })
    }
    @Test func `the removed lip stays in the original and goes in the port`() async throws {
        let original = Self.bin(2, 1, 40, .openSCADOriginal) {
            Self.compartments(2, 1)(&$0); $0.lipStyle = .removed; $0.heightMode = .externalMillimeters
        }
        try await expectBin("bins_lip1_mode2", original)
        var port = original
        port.lipStyleShapesWall = true
        try await expectBin("bins_lip1_mode2_fixed", port)
        #expect(abs(BinDesign(original).topHeight - 40) < 1e-9 && abs(BinDesign(port).topHeight - 36.452) < 1e-9)
    }
    @Test func `the lip patch changes nothing for a regular lip`() throws {
        let a = try refs.metrics("bins_2x1x3_div2x1"), b = try refs.metrics("bins_lip0_patched")
        #expect(abs(a.volume - b.volume) <= 1e-9 * a.volume)
    }
    @Test func `sub-divided feet lose their holes as in the original`() throws {
        let a = try refs.metrics("bins_divbase2_holes"), b = try refs.metrics("bins_divbase2_noholes")
        #expect(abs(a.volume - b.volume) <= 1e-9 * a.volume)
    }
    @Test func `internal block height with compartments reproduces the original`() async throws {
        // Q3: unvalidated, as the page never offers this combination
        try await expectBin("bins_internal_div", Self.bin(3, 2) { Self.compartments(2, 2)(&$0); $0.internalHeight = 10 })
    }
    // One test per remaining case of the table, written the same way: bins_3x2x6_div3x2_full,
    // bins_6x1x6_div3x1_auto, bins_2x2x2_div2x2, bins_noscoop, bins_scoop05_zsnap, bins_lip2_mode2,
    // bins_lip2_mode2_fixed, bins_lip0_patched, bins_1x1x6_div4x4, bins_half_0_5, bins_corners_half,
    // bins_corners_refined, bins_corners_style0, bins_divbase2_holes, bins_divbase2_noholes, bins_cyl_x,
    // bins_cyl_z, bins_internal_solid.
}
```

Imports as in `BaseplateTests.swift` (`Testing`, `Cadova`, `GridfinityRebuilt`, `GridfinityTestSupport`, `@testable import GridfinityModels`).

Write every remaining test explicitly (no loops over a table, so a failure names its case). Plus: `BinDesign(BinConfiguration()).storageHeight == 37`, `topHeight` 45.548, `width` 125.5; `tabsPossible` false at `gridZ = 2` and true at 3.

- [ ] **Step 3: Run, expect a build error.**

- [ ] **Step 4: Implement** `BinConfiguration.swift` and `BinDesign.swift` as above, with `productionFillets` set to the spike's decision.

- [ ] **Step 5: Run; expect PASS.** Whole bins are large meshes: if a case's symmetric difference exceeds 0.05 mm^3 with volume and bounds passing, measure the shell, the base and the cutters separately against scratch OpenSCAD exports, find the cause, and only if it is tessellation noise give that case a recorded limit (measured noise times at most 10, below the smallest mutation defect). If `productionFillets` is `.offset`, add the test the spike's table asks for: `bins_2x2x6_div1x1_tab3` built with `productionGeometry()` against the reference, with its measured symmetric difference recorded as its limit, and its volume within 1e-3 relative. Mutations: `wallLipStyle` returning `c.lipStyle` always (the unpatched lip cases fail); `divisionX` passing 0; `topHeight` without the lip term. Each must fail a test. Run the whole package (`swift test --skip-update`).

- [ ] **Step 6: Images.** Sections of `bins_3x2x6_div3x2_full` at x = 0 (through the middle column: full tab, scoop, dividers, feet), `bins_internal_div` at x = -31 (Q3: compartments on the base slab), `bins_cyl_z` at y = 0. Read them; describe each and record the Q3 observations in the report (floor height, divider tops).

- [ ] **Step 7: Commit** (controller). Files: `BinConfiguration.swift`, `BinDesign.swift`, `Reference/generate.py`, `Reference/reference.json`, `BinTests.swift`. Message: `Add the standard bin configuration and design`.

---

### Task 7: Bin validation, input and page choices

**Files:**
- Create: `GridfinityCustomizers/Sources/GridfinityModels/BinInput.swift`
- Test: `GridfinityCustomizers/Tests/GridfinityModelsTests/BinValidationTests.swift`, `BinInputTests.swift`

**Interfaces:**
- Consumes: `BinConfiguration`, `BinDesign`, the enums of Task 6.
- Produces (`public`):
  - `struct BinLimits` (static ranges, starting values below; Task 8 replaces the maxima by measurement).
  - `extension BinConfiguration { func validated() -> BinConfiguration }`.
  - `enum BinHeightStyle: String, CaseIterable { case sevenMillimeterUnits, internalHeight, externalHeight; var mode: HeightMode }` and `enum BinLipStyle: Int, CaseIterable { case regular = 0, removed, removedKeepHeight; var lipStyle: LipStyle }` (page-facing wrappers; `LipStyle` and `HeightMode` live in `GridfinityRebuilt`, which never conforms to Cadova's parameter protocols).
  - `struct BinInput: Sendable, Equatable` with `static let defaults` and `var configuration: BinConfiguration` (validated).
  - `ParameterChoice` conformances with these display names: `BinInterior` Compartments, Cylinders, Solid; `TabStyle` Full, Auto, Left, Center, Right, None; `BinHoleStyle` None, Magnet, Magnet and screw, Magnet and screw (printable slit), Refined (no glue); `CylinderOrientation` Along X, Along Y, Vertical; `BaseDivision` Auto, 1, 2, 3, 4; `BinHeightStyle` 7 mm units, Internal height, Overall height; `BinLipStyle` Regular lip, No lip, No lip (same height).

`BinLimits` starting values:

```swift
public struct BinLimits: Sendable {
    /// Grid cells per axis, in steps of half a cell. 6 x 6 (252 mm) is about the largest common bed.
    public static let gridSize = 0.5...6.0
    public static let gridStep = 0.5
    /// A 1 unit bin has a 2 mm storage height, under the 2.2 mm floor, so its cutters are inverted.
    /// The shortest bin is 2 units (storage height 9 mm).
    public static let unitsHeight = 2.0...12.0
    /// The millimeter ranges give the same storage heights, 9 to 79 mm: internal = storage - 2.2,
    /// overall (to the wall top, without the lip) = storage + 5.
    public static let internalHeight = 6.8...76.8
    public static let externalHeight = 14.0...84.0
    public static let minimumStorageHeight = 9.0
    public static func heightRange(for mode: HeightMode) -> ClosedRange<Double> { /* by mode */ }
    /// Compartments per axis (divx, divy); at most `compartmentsPerCell` per grid cell (Q28).
    public static let compartments = 1...12
    public static let compartmentsPerCell = 4
    public static let scoop = 0.0...1.0
    public static let cylinders = 1...12
    public static let cylinderDiameter = 1.0...40.0
    public static let cylinderHeight = 0.5...80.0
    public static let cylinderDepth = 0.0...80.0
    /// The page's control; validated() also keeps it under the storage height.
    public static let internalBlockHeight = 0.0...80.0
}
```

`validated()`, in this order:

1. `gridX`, `gridY`: clamped to `gridSize`, then rounded to the nearest `gridStep` (`(v / 0.5).rounded() * 0.5`).
2. `gridZ`: clamped to `heightRange(for: heightMode)`. In the overall-height mode with `lipStyle == .removed` the original subtracts `h_lip` (Q2), so `gridZ` is raised to at least `externalHeight.lowerBound + hLip` (17.548): every bin keeps a storage height of at least 9 mm.
3. `compartmentsX`: clamped to `1...min(12, max(1, Int((4 * gridX).rounded(.down))))`; the same for Y.
4. `scoop`: clamped to `0...1` (Q19). Cylinder counts and sizes: clamped to their ranges.
5. `internalHeight`: for the solid interior clamped to `0...max(storageHeight - 0.1, 0)` (above that the block would rise past its default top); for the other interiors set to 0 (Q3).
6. `onlyCorners`: kept only for hole styles 1 to 3 (Q6, Q22).

`BinInput` (the page's values, defaults chosen for the page; the original's 0 compartments become an explicit choice, Q1):

```swift
public struct BinInput: Sendable, Equatable {
    public static let defaults = BinInput()
    public var gridX = 3.0
    public var gridY = 2.0
    public var heightStyle: BinHeightStyle = .sevenMillimeterUnits
    public var unitsHeight = 6.0
    /// 34.8 mm inside and 42 mm overall are the same bin as 6 units.
    public var internalHeight = 34.8
    public var externalHeight = 42.0
    public var snapHeight = false
    public var lipStyle: BinLipStyle = .regular
    public var interior: BinInterior = .compartments
    public var compartmentsX = 1
    public var compartmentsY = 1
    public var tabStyle: TabStyle = .auto
    public var scoop = 1.0
    public var cylindersX = 3
    public var cylindersY = 2
    public var cylinderDiameter = 10.0
    public var cylinderHeight = 1.0
    public var cylinderDepth = 1.0
    public var cylinderOrientation: CylinderOrientation = .z
    public var internalBlockHeight = 0.0
    public var holeStyle: BinHoleStyle = .refined
    public var onlyCorners = false
    public var baseDivisionX: BaseDivision = .auto
    public var baseDivisionY: BaseDivision = .auto
    /// The color of the part named "Bin" (OpenSCAD's tomato). It does not change the geometry.
    public var color = Color(hex: "#FF6347")
    public init() {}

    /// The validated configuration, with the height from the field that matches `heightStyle`.
    public var configuration: BinConfiguration { /* map every field, gridZ by heightStyle, then validated() */ }
}
```

- [ ] **Step 1: Failing tests** (`BinValidationTests.swift`, `BinInputTests.swift`): in-range configurations unchanged (the defaults, a 6x6x12 bin with 12 x 12 compartments, a cylinder bin); `validated()` idempotent; grid sizes clamped and rounded (`0.2` to `0.5`, `1.3` to `1.5`, `7` to `6`); heights clamped per mode, and the lip-removed overall height raised to 17.548 with `BinDesign(...).storageHeight >= 9` for every mode and lip style at the lower bounds; compartments: 0 becomes 1, 13 becomes 12, 4 at `gridX = 0.5` becomes 2, 12 at `gridX = 6` stays 12; scoop `-0.5` to 0 and `1.5` to 1; internal height kept for solid (10 stays 10, 50 on a 37 mm bin becomes 36.9) and zeroed for compartments and cylinders; `onlyCorners` cleared for hole styles 0 and 4 and kept for 1 to 3; `lipStyleShapesWall` stays true. Input mapping: each height style puts its own value into `gridZ` with its mode; `defaults.configuration` is a 3x2x6 bin with one compartment, auto tab, scoop 1, refined holes; `BinLipStyle` and `BinHeightStyle` map to `LipStyle` and `HeightMode` raw value for raw value.

- [ ] **Step 2: Run, expect a build error. Step 3: Implement. Step 4: Run; expect PASS.** Mutation: drop the per-cell compartment cap; the 0.5 test must fail.

- [ ] **Step 5: Commit** (controller). Files: `BinInput.swift`, `BinValidationTests.swift`, `BinInputTests.swift`. Message: `Add bin validation, input mapping and page choices`.

---

### Task 8: Build-time benchmark and limits

**Files:**
- Test: `GridfinityCustomizers/Tests/GridfinityModelsTests/BinBuildTimeTests.swift` (opt-in, `GRIDFINITY_BENCH=1`)
- Modify: `GridfinityCustomizers/Sources/GridfinityModels/BinInput.swift` (limits), `BinDesign.swift` (`productionFillets`, if the table changes it)
- Create: `docs/superpowers/notes/2026-11-21-bin-build-times.md`

**Interfaces:**
- Consumes: `BinDesign.productionGeometry()`, `processCPUSeconds()`.

- [ ] **Step 1: Benchmark test**, modelled on `BuildTimeTests.swift` (read it): a fresh `ModelFileGenerator.evaluate` per run measuring bounds and volume, median of three, with wall time (`ContinuousClock`) and CPU time (`processCPUSeconds()` before and after) per run. A `Case` has a label and a `BinConfiguration` built through `validated()` (extra cases from `GRIDFINITY_BIN_EXTRA` skip validation to probe beyond the limits: semicolon separated `gx,gy,gz,divx,divy` with interior compartments). Print `BENCH | label | median wall s | median cpu s | runs | volume`. Cases:

| Label | Configuration |
|---|---|
| 1x1x2, 1 compartment | smallest |
| 3x2x6, 1 compartment (page default) | `BinInput.defaults.configuration` |
| 3x2x6 solid, refined holes (original default) | `BinConfiguration()` |
| 6x6x6, 2 x 2 compartments, auto tabs | partial tabs, few compartments |
| 6x6x6, 3 x 3 compartments, center tabs | partial tabs on both sides, the most pieces per compartment |
| 6x6x6, 6 x 6 compartments | one per cell |
| 6x6x12, 12 x 12 compartments, refined holes | the range corner |
| 6x6x12, 12 x 12 compartments, base division 4 x 4, magnet holes | corner plus 576 feet |
| 6x6x6, 12 x 12 vertical cylinders, diameter 15 | cylinders corner |
| 6x6x6 solid, base division 4 x 4, slit holes | feet only |

Run with `GRIDFINITY_BENCH=1 swift test --skip-update --no-parallel --filter BinBuildTime` from `GridfinityCustomizers/` (debug build, as the baseplate's note).

- [ ] **Step 2: Apply the rule.** Every in-range configuration builds natively in under 5 s of CPU time (a browser builds on one thread, so CPU time, not wall time, bounds the page's build). Apply the spike's decision table again to the corner case with real cutters: if `productionFillets` misses the rule and a row below it in the table holds, switch to that row and re-run. Then, if the corner still exceeds 5 s, lower in this order until it holds: the compartment maximum (not below 6), the cylinder maximum (not below 6), the base division choices (drop 4, then 3), the grid maximum (not below 4). Do not raise the grid maximum above 6 even if the numbers allow it. Probe one step beyond each limit with `GRIDFINITY_BIN_EXTRA` and record it.

- [ ] **Step 3: Note** `docs/superpowers/notes/2026-11-21-bin-build-times.md`: date, machine, build configuration, method, the table (wall and CPU medians, runs, volume), the probes beyond the limits, the limits chosen with the reason for each, the fillet setting in production, and the Cadova segmentation in use (the phase 1 decision: Cadova's default). Update the doc comments of `BinLimits` with the measured numbers, as `BaseplateLimits` does.

- [ ] **Step 4: Run the package's tests** (limits changed, so validation tests may need their maxima updated to read from `BinLimits`).

- [ ] **Step 5: Commit** (controller). Files: `BinBuildTimeTests.swift`, `BinInput.swift`, `BinDesign.swift` if changed, the note. Message: `Measure bin build times and set the limits`.

---

### Task 9: The bin customizer executable and its catalog tests

**Files:**
- Modify: `GridfinityCustomizers/Sources/gridfinity-bin/main.swift`
- Test: `GridfinityCustomizers/Tests/GridfinityModelsTests/BinCatalogTests.swift`

**Interfaces:**
- Consumes: `BinInput`, `BinDesign`, `BinLimits`, the choice enums.
- Produces: the executable's `Project`: one model "Bin", one part "Bin".

- [ ] **Step 1: Write `main.swift`** following `Sources/gridfinity-baseplate/main.swift` (read it: declarations in the project body list nothing, a parameter is listed only where it is read, in read order). Every default from `BinInput.defaults`, every range from `BinLimits`. The parameters, in page order, with descriptions naming the OpenSCAD variable:

| Label | Type, range | Read when | OpenSCAD |
|---|---|---|---|
| Grid width | number, `gridSize`, step 0.5, unit cells | always | `gridx` |
| Grid depth | number, `gridSize`, step 0.5, unit cells | always | `gridy` |
| Height style | choice (7 mm units, Internal height, Overall height) | always | `gridz_define` |
| Height | number, `unitsHeight`, step 1, unit units | 7 mm units | `gridz` |
| Internal height | number, `internalHeight`, step 1, unit mm | Internal height | `gridz` |
| Overall height | number, `externalHeight`, step 1, unit mm; the description says the regular lip adds 3.55 mm above it (Q25) | Overall height | `gridz` |
| Snap to 7 mm | boolean | the two mm styles | `enable_zsnap` |
| Lip style | choice (Regular lip, No lip, No lip (same height)) | always | `style_lip` |
| Interior | choice (Compartments, Cylinders, Solid) | always | `divx`/`divy`, `cdivx`/`cdivy` |
| Compartments X, Compartments Y | integer, `compartments`, unit compartments; the description says at most 4 per grid cell | Compartments | `divx`, `divy` |
| Tab style | choice (Full, Auto, Left, Center, Right, None); the description says a tab narrower than the compartment needs a compartment over 53.2 mm wide | Compartments and `BinDesign.tabsPossible` | `style_tab` |
| Scoop | number, `scoop`, step 0.1 | Compartments | `scoop` |
| Cylinders X, Cylinders Y | integer, `cylinders`, unit cylinders | Cylinders | `cdivx`, `cdivy` |
| Cylinder diameter | number, `cylinderDiameter`, unit mm | Cylinders | `cd` |
| Cylinder height | number, `cylinderHeight`, unit mm; "how far each hole reaches past the recess floor; the hole is twice this long, centered on it" | Cylinders | `ch` |
| Recess depth | number, `cylinderDepth`, unit mm | Cylinders | `c_depth` |
| Cylinder orientation | choice (Along X, Along Y, Vertical) | Cylinders | `c_orientation` |
| Internal block height | number, `internalBlockHeight`, unit mm; "0 keeps the default" | Solid | `height_internal` |
| Holes | choice (None, Magnet, Magnet and screw, Magnet and screw (printable slit), Refined (no glue)); the description says sub-divided feet (half cells, base division above 1) get holes only with Only corners (Q4) | always | `style_hole` |
| Only corners | boolean | hole styles 1 to 3 | `only_corners` |
| Base division X, Base division Y | choice (Auto, 1, 2, 3, 4) | always | `div_base_x`, `div_base_y` |
| Color | color | always | |

The heights are declared inside the `switch heightStyle` cases as the lidded bin does, so only the active one is listed. The reads build a `BinInput`; then `let design = BinDesign(input.configuration)`, and:

```swift
Metadata(
    title: "Gridfinity Bin",
    description: """
    A Gridfinity bin: compartments with label tabs and a finger scoop, cylindrical holes, or a \
    solid block, on feet with magnet, screw or press-fit magnet holes.

    Bin: \(cells(design.configuration.gridX)) x \(cells(design.configuration.gridY)) cells, \(millimeters(design.width)) x \
    \(millimeters(design.depth)) x \(millimeters(design.topHeight)) mm

    Original Gridfinity system by Zachary Freedman and Voidstar Lab LLC. Bin design from \
    gridfinity-rebuilt-openscad by Kenneth Hodson. This is a port to Swift and Cadova.
    """,
    author: "David Green (port)",
    license: "MIT"
)

await Model("Bin") {
    design.productionGeometry().inPart(name: "Bin", color: color)
}
```

`millimeters` as in the baseplate's `main.swift`; `cells` the same formatter (so 1.5 prints "1.5" and 3 prints "3"). The bin already stands on its feet at z = 0.

- [ ] **Step 2: Catalog tests** (`BinCatalogTests.swift`). Reuse `CatalogTests.Catalog`, `.Model`, `.Parameter`, `.Option`, `.JSONValue` and `CatalogTests.meshBounds(of:)` (same module), with this suite's own `executable` (`.build/debug/gridfinity-bin`), `run(_:in:)` and `catalog(values:)` (copy the baseplate suite's three functions with the product name changed). Tests:
  - one model "Bin", title "Gridfinity Bin", author, license MIT, the credits sentence, `Bin: 3 x 2 cells, 125.5 x 83.5 x 45.55 mm` for the defaults, no em dash;
  - the description follows the parameters (`Grid width` 1.5, Height 3: `Bin: 1.5 x 2 cells, 62.5 x 83.5 x 24.55 mm`);
  - the controls follow the interior: with `base = ["Grid width", "Grid depth", "Height style", "Height", "Lip style", "Interior"]` and `tail = ["Holes", "Base division X", "Base division Y", "Color"]`, Compartments lists `base + ["Compartments X", "Compartments Y", "Tab style", "Scoop"] + tail`, Cylinders `base + ["Cylinders X", "Cylinders Y", "Cylinder diameter", "Cylinder height", "Recess depth", "Cylinder orientation"] + tail`, Solid `base + ["Internal block height"] + tail`;
  - Tab style disappears at Height 2 (Q26);
  - the height styles: Internal height lists "Internal height", "Snap to 7 mm" in place of "Height", and Overall height "Overall height", "Snap to 7 mm";
  - Only corners appears after Holes for Magnet, Magnet and screw, Magnet and screw (printable slit) and not for None or Refined (Q6, Q22);
  - choices list their options in order with display names and values (Interior `compartments`, `cylinders`, `solid`; Tab style `0` to `5`; Holes `0` to `4`; Base division `0` to `4`; Lip style `0` to `2`);
  - defaults, ranges, steps, units and types come from `BinInput.defaults` and `BinLimits` (25 parameters in total, collected from the catalogs of all three interiors and the three height styles); Color is `#ff6347`;
  - the download sits on the bed: build `Bin` into a temporary directory; min z 0, max z `design.topHeight` within 1e-6, width and depth equal `design.width` and `design.depth` (the wall is 0.004 mm wider than `gx * 42 - 0.5`: compare with the OpenSCAD bounds, 125.504, and state it in the test), part name `Bin`, the color in the 3MF.

- [ ] **Step 3: Build and run.** `swift build --skip-update && swift test --skip-update` from `GridfinityCustomizers/`; then `swift run --skip-update gridfinity-bin` writes `Models/Bin.3mf`; report its bounds and the time it took.

- [ ] **Step 4: Commit** (controller). Files: `Sources/gridfinity-bin/main.swift`, `BinCatalogTests.swift`. Message: `Add the standard bin customizer`.

---

### Task 10: Site layout entry

**Files:**
- Modify: `.github/site-layout.json`

- [ ] **Step 1:** Add the entry (keep the column alignment of the file):

```json
{ "id": "standard",  "package-path": "GridfinityCustomizers", "product": "gridfinity-bin",       "site-path": "bins/standard" }
```

The workflow needs no change: its matrix comes from this file, and each matrix job builds only its `product`. The redirect at the site root stays on `lidded`.

- [ ] **Step 2:** `bash .github/scripts/test-assemble-site.sh` from `$WT` prints `all checks passed` (it assembles the real layout with fake parts, so the new entry is covered). `jq . .github/site-layout.json` parses.

- [ ] **Step 3: Commit** (controller). Files: `.github/site-layout.json`. Message: `Publish the standard bin at bins/standard`.

---

### Task 11: Documentation

**Files:**
- Modify: `GridfinityCustomizers/README.md`, `README.md`, `GridfinityRebuilt/README.md`

- [ ] **Step 1: `GridfinityCustomizers/README.md`:** a section "The bin page" like "The baseplate page": what it is (a port of `gridfinity-rebuilt-bins.scad`), one model "Bin" of one part "Bin", the description line it reports, the control table (label, shown when, range, default, OpenSCAD name) from Task 9 with the limits of Task 8, and the differences from the original: the Interior choice (Q1), the lip styles really remove the lip (Q21, with `BinConfiguration.openSCADOriginal`), Internal block height only for Solid (Q3), Only corners only for hole styles 1 to 3 (Q6, Q22), sub-divided feet without holes unless Only corners (Q4), the overall height without the lip (Q25), at most 4 compartments per cell (Q28), the custom `cut()` layouts of the file's examples need source editing and are not offered. Update the package description (the bin is no longer planned), the test count, `swift run gridfinity-bin`, the benchmark variable, and the page URL `https://xeresrazor.github.io/Cadovafinity/bins/standard/`.
- [ ] **Step 2: Root `README.md`:** the standard bin page in the page list and a short "Standard bin" section like "Baseplate"; the Repository table row of `GridfinityCustomizers` (baseplate and standard bin, test count) and `GridfinityRebuilt` (test count).
- [ ] **Step 3: `GridfinityRebuilt/README.md`:** move the compartment cutters, tab styles and scoops from "Not yet ported" to "Ported" (`BlockCutter`, `BinGeometry.cut`, `cutEqual`, `cutCylinders`, the profiles, `ConvexPolytope` and `minkowskiSum`, `FilletSettings`), with one paragraph on how the fillets are built and why (no Minkowski in Cadova; exact sums with OpenSCAD's sphere; the production setting from the spike note).
- [ ] **Step 4:** `grep -rn $'\xe2\x80\x94' README.md GridfinityCustomizers GridfinityRebuilt docs/superpowers/notes/2026-11-21-* --include='*.md' --include='*.swift' --include='*.py'` prints nothing.
- [ ] **Step 5: Commit** (controller). Message: `Document the standard bin page and the cutter port`.

---

### Task 12: Final review

- [ ] **Step 1:** All three packages build and pass from a clean state of `.build/debug` products (`swift build --skip-update && swift test --skip-update` in `GridfinityRebuilt`, `LiddedBin`, `GridfinityCustomizers`); report counts against Task 1's baseline. `bash .github/scripts/test-assemble-site.sh` passes. Em dash grep clean over the changed files. `git status` (read-only, by the controller) shows nothing unexpected.
- [ ] **Step 2:** Whole-phase review on the most capable model, given the code and the OpenSCAD source (not this plan's conclusions): fidelity of `BlockCutter` to lines 304 to 434 branch by branch (every `if`, every translate, the `t/1000` radii, the `+0.001` offsets), of `cutterProfile` to lines 436 to 466 including the negative-size `square` case, of `cut`, `cutEqual`, `cutCylinders`; the convex decomposition's exactness (the outer half-space union, the degenerate test, the rotation maps); test strength (which branches the reference cases do not reach, which constants volume and symmetric difference cannot see); the quirk table against the code; the page's controls against the original's parameters (every `bins.scad` parameter either offered, replaced by a documented choice, or fixed); validation edge cases (half cells with 4 compartments per cell, the 2 unit minimum in every height mode); build time and the WebAssembly risk (the corner case, the fillet setting, the sphere count, the mesh size of the download); licenses and credits on the page and in the files.
- [ ] **Step 3:** Fix what the review finds (each fix with its test), and update the spec's roadmap if the review changes phases 3 and 4 (the lite bin builds the cutters three times, so the bin's corner time is its input).

---

### Task 13: Push, deployment check and the landing page card (USER steps)

- [ ] **Step 1 (USER):** push the branch `standard-bin` and merge it to `main` as you prefer (the workflow runs on pushes to `main`). The agent does not push. If the spiral vase branch is merged first, resolve the conflicts in `.github/site-layout.json`, `GridfinityCustomizers/Package.swift` and the READMEs by keeping both entries.
- [ ] **Step 2 (USER):** when the run finishes, report: all matrix jobs (lidded, baseplate, standard) and the assemble and deploy jobs succeeded; `https://xeresrazor.github.io/Cadovafinity/bins/standard/` loads; switching Interior between Compartments, Cylinders and Solid changes the preview and the listed controls; Tab style changes the tabs; the time the page takes to build the default bin and the largest in-range bin (6x6, Height 12, the compartment maximum, refined holes) with a stopwatch; the default download opens in a slicer as one part named Bin, standing on its feet. If the largest bin takes over about 30 s in the browser, tell the agent: the limits are then lowered in a follow-up with the numbers recorded in the build-times note.
- [ ] **Step 3:** after the user confirms, update the landing page repository `/Users/shinohara/Downloads/3D Printing/Gridfinity/XeresRazor.github.io`: a card in `customizers.json` (title "Gridfinity bin", a one-sentence description of the page's choices, `url` `/Cadovafinity/bins/standard/`, tags `Gridfinity`, `bin`, `source` `https://github.com/XeresRazor/Cadovafinity`, `updated` the date), and the fallback links in `index.html` and `script.js` next to the two existing ones. The controller commits there; the user pushes.

---

## Self-Review

- **Spec coverage:** phase 2 of the spec (solid and cylinder interiors with holes, then the compartment cutters with the spike first, tab styles, scoop and fillets; exit with `bins/standard/` live): Tasks 2 to 6 build the geometry, Task 2 is the spike the spec asks for with both constructions and the production rule, Tasks 7 to 9 the page, Task 10 the publishing, Task 13 the exit. Behavior decisions: compartment counts at least 1 with an Interior choice (Q1, Tasks 6, 7, 9), `height_internal` only for Solid after a reference (Q3, Tasks 6, 7), scoop clamped (Q19, Task 7), distinct hole style names (Q12, `BinHoleStyle`), dead code dropped (Q5). Verification: 5 to 10 reference cases per module group (profiles 11, cutters 11 plus 4 raw, cuts 8, spike 5, whole bins 29), cross-section images for each new geometry class (Tasks 2, 4, 5, 6), the build-time method with CPU time (Task 8). The segmentation policy is phase 1's (Cadova default), restated in Task 8's note; only the fillet sphere's count may differ, by the spike's table.
- **Placeholder scan:** exact code is given for the polytope type, the sphere and circle points, the fillet types, the profiles, the extrusions, the cutter, the cuts, the configuration and the design; the three 2D helpers (`convexHull2D`, `clipped`, `offsetMitered`), `heightRange(for:)`, `BinInput.configuration` and the remaining whole-bin tests are specified by contract and are standard; `productionFillets` is set from the spike's recorded decision, by a table with every outcome.
- **Type consistency:** `ConvexPolytope.prism(_:z:)`, `box(x:y:z:)`, `columnHalfSpaces(_:)`, `subtracting(halfSpaces:)`, `intersecting(halfSpaces:)`, `mapped(_:translation:)`, `translated(by:)` (Task 2) are used in Tasks 2 and 4; `cutterProfile(height:length:scoop:binHeight:segments:)`, `cutterTab(height:tab:angle:)`, `mainExtrusion(_:)`, `tabExtrusions(type:xlen:cut:)` (Task 3) in Task 4; `BlockCutter(bin:x:y:w:h:tab:scoop:filleted:)` and `BinGeometry.fillets` (Task 4) in Task 5; `cut(x:y:w:h:tab:scoop:)`, `cutEqual(countX:countY:tab:scoop:)`, `cutCylinders(countX:countY:diameter:cylinderHeight:depth:orientation:)` (Task 5) in Task 6; `FilletSettings` and `FilletedPieces(pieces:radius:settings:)` (Task 2) in Tasks 4 and 6; `BinConfiguration`, `BinDesign` (`storageHeight`, `topHeight`, `width`, `depth`, `tabsPossible`, `geometry(cornerSegments:fillets:)`, `productionGeometry()`, `productionFillets`), `BinLimits`, `BinInput`, `BinHeightStyle`, `BinLipStyle` are named the same in Tasks 6 to 9; `processCPUSeconds()` (Task 2) in Task 8.
- **Known risks:** (1) the exact fillets' cost: a 6x6 bin at the compartment maximum has up to about 1,000 convex hulls of tens of thousands of points, and a browser builds on one thread; the spike and the benchmark decide, with the offset and fewer compartments as fallbacks. (2) Vertex enumeration by plane triples is cubic in the plane count; with the scoop arc at Cadova's default segmentation a profile has about 40 edges, which Task 8 measures as part of the build. (3) Whole-bin symmetric differences over large meshes may show more tessellation noise than 0.05 mm^3; the per-case rule applies. (4) Two matrix jobs build from `GridfinityCustomizers` with the same cache key; the second cache save may be skipped, which costs time but not correctness. (5) The spiral vase branch edits the same layout, `Package.swift` and READMEs.
