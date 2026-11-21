# Spiral vase build times (native)

Date: 2026-11-21. Machine: Apple M4 Max, 16 cores (`sysctl -n machdep.cpu.brand_string`). Toolchain: Swift 6.4.1. Build: release (`-c release -Xswiftc -enable-testing`) for the limits, debug recorded alongside.

## Method

`GridfinityCustomizers/Tests/GridfinityModelsTests/VaseBuildTimeTests.swift` (opt-in). Each run builds `VaseDesign(configuration).placedBin()` or `placedBase()`, the production geometry with Cadova's default segmentation, in a fresh `ModelFileGenerator.evaluate` that measures bounds and volume, so the whole tree is evaluated. Wall time is `ContinuousClock`; CPU time is the process's CPU time over all threads (`CLOCK_PROCESS_CPUTIME_ID`) over the same run. Median of three runs, serialized (`--no-parallel`). The runs agree within a few percent, so no run was served from a cache.

The rule: every configuration in range builds natively in under 5 s of CPU time in a release build. The page builds in WebAssembly on one thread, so CPU time, not wall time, is the guide (Manifold spreads a native build over the cores, which wall time hides). CPU time includes the thread pool's idle spinning: the default 1x1x6 bin, 0.08 s of wall time, shows 1.0 s of CPU. That error is on the conservative side.

The CPU time depends on the machine's load. Runs while another test suite used the cores showed up to 15 percent less CPU time (and more wall time) than runs on a quiet machine; the tables below are from a quiet machine (load average under 4, no other build running), which gives the larger CPU times.

Commands, from `GridfinityCustomizers/`:

```
GRIDFINITY_BENCH=1 swift test --skip-update -c release -Xswiftc -enable-testing --no-parallel --filter VaseBuildTime
GRIDFINITY_BENCH=1 swift test --skip-update --no-parallel --filter VaseBuildTime
```

`-Xswiftc -enable-testing` lets the test target's `@testable import GridfinityModels` compile in release. Extra configurations, unvalidated so they can go beyond the limits: `GRIDFINITY_VASE_EXTRA="gx,gy,units,compartments,layer[,nozzle[,tab]];..."` (line width defaults to the larger of the layer and 0.25, tab is the raw `VaseTabStyle`, default continuous). `GRIDFINITY_EXTRA_ONLY=1` skips the standard list, `GRIDFINITY_RUNS=n` sets the run count.

"Slabs" is `slabIndices.count * (compartments - 1)`: the layer-tall boxes that tie each divider to one wall per layer (`block_divider`, lines 301 to 312). The standard list is validated, so its labels name the requested compartments and the table names the ones built. The "most slabs" rows are the validated 6x6 bins with the most slabs over layer heights 0.1 to 0.6 (steps of 0.005) and heights 2 to 12 units (steps of 0.25).

## Results at the chosen limits

Wall and CPU in seconds, medians of three. Release on a quiet machine; debug right after, with a little more load.

| Configuration | Built with | Slabs | Release wall | Release CPU | Debug wall | Debug CPU | Volume (mm^3) |
|---|---|---|---|---|---|---|---|
| 1x1x6, 2 compartments (default) | 2 | 102 | 0.09 | 1.00 | 0.08 | 1.01 | 11914.4 |
| 2x1x6, 6 compartments, broken | 6 | 510 | 0.10 | 1.25 | 0.10 | 1.27 | 26110.6 |
| 1x1x6, 3 compartments, broken, line 1.0, layer 0.6 | 3 | 118 | 0.07 | 0.83 | 0.07 | 0.84 | 21202.3 |
| 1x1x12, 3 compartments, broken, line 1.0, layer 0.1 | 3 | 1572 | 0.21 | 2.25 | 0.21 | 2.22 | 38728.5 |
| 3x3x6, 6 compartments, auto | 6 | 510 | 0.11 | 1.35 | 0.11 | 1.35 | 69675.3 |
| 1x1x12, 3 compartments, layer 0.1 | 3 | 1572 | 0.22 | 2.05 | 0.22 | 2.07 | 12601.7 |
| 6x6x12, 1 compartment, layer 0.1 | 1 | 0 | 0.10 | 1.10 | 0.11 | 1.05 | 69636.4 |
| 6x6x12, 12 compartments, layer 0.1 | 5 | 3144 | 0.45 | 3.87 | 0.47 | 3.79 | 108410.2 |
| 6x6x12, 12 compartments, layer 0.1, broken (slowest in range) | 5 | 3144 | 0.49 | 4.20 | 0.51 | 4.20 | 109231.1 |
| 6x6x12, 12 compartments, layer 0.1, line 1.0 | 5 | 3144 | 0.44 | 3.45 | 0.44 | 3.38 | 339587.3 |
| 6x6x12, 12 compartments, layer 0.1, no floor | 5 | 3152 | 0.47 | 3.76 | 0.47 | 3.72 | 90134.9 |
| 6x6x12, 12 compartments, layer 0.1, 10 bottom layers | 5 | 3116 | 0.47 | 3.89 | 0.47 | 3.92 | 150498.6 |
| 6x6x12, 12 compartments, layer 0.35 | 12 | 2442 | 0.28 | 2.76 | 0.27 | 2.80 | 420469.1 |
| 6x6x12, 12 compartments, layer 0.6, line 1.0 | 12 | 1419 | 0.16 | 1.89 | 0.17 | 1.91 | 686756.0 |
| Most slabs: 6x6x9, layer 0.115, continuous | 8 | 3500 | 0.44 | 3.96 | 0.45 | 4.00 | 111012.9 |
| Most slabs: 6x6x9, layer 0.115, broken | 8 | 3500 | 0.44 | 4.00 | 0.46 | 3.97 | 112449.5 |
| Most slabs with 12 compartments: 6x6x6, layer 0.115, continuous | 12 | 3498 | 0.39 | 3.69 | 0.41 | 3.54 | 100024.6 |
| Most slabs with 12 compartments: 6x6x6, layer 0.115, broken | 12 | 3498 | 0.40 | 3.91 | 0.42 | 3.82 | 102282.1 |
| Most slabs at 12 units: 6x6x12, layer 0.135, broken | 7 | 3486 | 0.41 | 3.88 | 0.42 | 3.82 | 135371.5 |
| Base | | 0 | 0.03 | 0.35 | 0.03 | 0.32 | 2510.4 |
| Base, line 0.25 | | 0 | 0.03 | 0.35 | 0.03 | 0.33 | 958.3 |
| Base, line 1.0 | | 0 | 0.03 | 0.37 | 0.03 | 0.39 | 3919.3 |

The rows of 6x6x12 at layer 0.1 used a line width of 0.25 unless they say otherwise. Debug costs about the same as release: the time is in Manifold, which is the same in both.

The slowest in-range row's three release runs were 4.18, 4.29 and 4.20 s; a second release session, under load, gave a median of 4.07 s.

The thinnest margins of the ranges build cleanly: the 1x1 bin with three broken tabs at line width 1.0 (the pinch's corner cut keeps 0.346 mm, the tab cutter is 1.0 mm long) has the expected bounds (41.499 mm square, 40.548 mm tall), and its 64-segment build matches OpenSCAD in the reference case `vase_1x1_div3_broken_nozzle10` (volume, bounds and symmetric difference). The same bin at 12 units and layer 0.1 also builds, with bounds of 41.499 by 41.499 by 82.548 mm.

## The corner with the starting limits (release)

With the ranges of Task 15 (12 compartments at any layer height), the corner fails the rule:

| Configuration | Slabs | Wall | CPU | Volume (mm^3) |
|---|---|---|---|---|
| 6x6x12, 12 compartments, layer 0.1 | 8646 | 0.98 | 7.67 | 176193.8 |
| 6x6x12, 12 compartments, layer 0.1, broken | 8646 | 1.00 | 8.31 | 178451.3 |
| 6x6x12, 12 compartments, layer 0.1, line 1.0 (single run) | 8646 | 0.95 | 6.70 | 609485.6 |

The time follows the slab count. A 6x6x12 bin with one compartment at layer 0.1 takes 1.1 s, and the same bin with 12 compartments at layer 0.35 (2442 slabs) 2.8 s. Probes of 6x6x12 at layer 0.1 against the compartment count (release, continuous tabs, median of three, one session under load): 6 compartments (3930 slabs) 4.32 s, 7 (4716) 4.79 s, 8 (5502) 5.13 s, 10 (7074) 5.39 s. The grid and the height alone cost little, so the slab cap of the plan's Step 3 is used instead of lowering the height, the grid or the layer minimum.

## Probes beyond the cap (release, quiet machine, median of three)

The 3930-slab rows are the slowest bins of a 4000 cap, measured in three quiet sessions at 4.70 to 4.83 s (broken tabs); the 4488-slab row in two.

| Probe (6x6 unless noted, line 0.25) | Slabs | Wall | CPU | Volume (mm^3) |
|---|---|---|---|---|
| 12 units, layer 0.1, 6 compartments, continuous | 3930 | 0.53 | 4.42 | 118130.8 |
| 12 units, layer 0.1, 6 compartments, broken | 3930 | 0.55 | 4.75 | 119156.9 |
| 12 units, layer 0.11, 7 compartments, broken | 4284 | 0.57 | 4.80 | 130880.7 |
| 11 units, layer 0.1, 7 compartments, broken | 4296 | 0.53 | 4.62 | 120234.2 |
| 12 units, layer 0.105, 7 compartments, broken | 4488 | 0.60 | 4.98 to 5.06 | 129982.5 |
| 12 units, layer 0.1, 7 compartments, continuous | 4716 | 0.60 | 4.85 | 127853.0 |
| 12 units, layer 0.1, 7 compartments, broken | 4716 | 0.64 | 5.30 | 129084.3 |
| 7.5 units, layer 0.115, 12 compartments, continuous | 4499 | 0.50 | 4.42 | 119698.9 |
| 7.5 units, layer 0.115, 12 compartments, broken | 4499 | 0.52 | 4.79 | 121956.3 |
| 7.5 units, layer 0.105, 12 compartments, broken | 4928 | 0.53 | 4.88 | 120178.6 |
| 13 units, layer 0.1, 6 compartments, broken | 4280 | 0.61 | 4.96 | 127165.7 |
| 7x7 grid, 12 units, layer 0.1, 6 compartments, broken | 3930 | 0.55 | 4.66 | 142473.9 |

The time per slab grows with the height (taller walls and longer cutters), and on the tallest bins broken tabs cost up to 10 percent more than a continuous tab (8 to 9 percent at 3930 and 4716 slabs, none on 8.5-unit bins at 4000 slabs).

## Limits

- **Divider slabs: at most 3500** (`VaseLimits.maxSlabs`). `validated()`, after the other clamps, lowers the compartments until `slabIndices.count * (compartments - 1) <= maxSlabs`. The slowest bin in range, 6x6x12 at layer 0.1 with five compartments and broken tabs (3144 slabs), takes 4.20 s CPU (0.49 s wall) in release, at most 4.29 s in a single run. The cap leaves about 14 to 16 percent under the 5 s rule, the margin the standard bin keeps for the single-threaded browser build, which is slower than native. A cap of 4000 would also pass natively (its slowest bin, six compartments at the same height, takes 4.70 to 4.83 s) but with only 3 to 6 percent to spare, and at 4500 a 12-unit bin with 4488 slabs takes 5.0 s. Tall bins with thin layers therefore allow fewer compartments: at 12 units and layer 0.1, five.
- **Compartments: 1...12, at most 3 per cell** (unchanged). 12 compartments build in range wherever the slab cap allows them (2.8 s at 12 units and layer 0.35, 3.9 s at the cap).
- **Grid: 1...6 cells per axis, height 2 to 12 units** (unchanged; the millimeter ranges follow from the units). Neither sets the time without dividers: 6x6x12 with one compartment at layer 0.1 takes 1.1 s.
- **Layer height: 0.1...0.6 mm** (unchanged). The thin layers are kept; the slab cap limits their cost.
- **Line width: 0.25...1.0 mm** (unchanged). Line width 1.0 is the cheapest at a given slab count (3.45 s at 3144 slabs, against 3.87 s at line 0.25).
- **Base:** 0.35 s for every line width; no limit needed.

## Segmentation

The page uses Cadova's default segmentation, as decided in phase 1 (and as the baseplate, the lidded bin and the standard bin do); the times above were measured with it.
