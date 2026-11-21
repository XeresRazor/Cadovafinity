# Spiral vase build times (native)

Date: 2026-11-21. Machine: Apple M4 Max, 16 cores (`sysctl -n machdep.cpu.brand_string`). Toolchain: Swift 6.4.1. Build: release (`-c release -Xswiftc -enable-testing` for the benchmark test, `swift build -c release` for the executable).

## Method

The rule: every configuration in range downloads natively in under 5 s of CPU time in a release build, where a download is the build of the part and its 3MF export. The page builds in WebAssembly on one thread, so CPU time, not wall time, is the guide (Manifold spreads a native build over the cores, which wall time hides). The margin kept for the slower browser build is the standard bin's, about 14 percent: the slowest download takes at most about 4.3 s. CPU time includes the thread pool's idle spinning: the default 1x1x6 bin, 0.08 s of wall time, shows 1.0 s of CPU. That error is on the conservative side.

Two measurements:

- **The benchmark test,** `GridfinityCustomizers/Tests/GridfinityModelsTests/VaseBuildTimeTests.swift` (opt-in). Each run builds `VaseDesign(configuration).placedBin()` or `placedBase()`, the production geometry with Cadova's default segmentation, in a fresh `ModelFileGenerator.evaluate` that measures bounds and volume, so the whole tree is evaluated ("build"). It then times the download on its own: a fresh `ModelFileGenerator.build` of the part, named and colored as the page does it, written to 3MF data in memory ("download"), and records the triangle count and the 3MF size. Wall time is `ContinuousClock`; CPU time is the process's CPU time over all threads (`CLOCK_PROCESS_CPUTIME_ID`) over the same run. Median of three runs, serialized (`--no-parallel`). The runs agree within a few percent, so no run was served from a cache.
- **End to end:** the release `gridfinity-vase` executable run as the page's customizer runs it, one process per download (`CADOVA_CUSTOMIZER_REQUEST` with the model, the output directory and the parameter values), under `/usr/bin/time -l`. CPU is user plus system time, memory is the peak resident set size, and the 3MF's size and triangle count are read from the file written. This includes the process start and the catalog of parameters, about 0.05 s more than the benchmark's download.

The CPU time depends on the machine's load: runs while other work used the cores show up to 15 percent less CPU time (and more wall time) than runs on a quiet machine. The tables below were measured with a load average of 7.5 to 12.6 on the 16 cores. The 3144-slab bin below took 4.22 to 4.43 s end to end in these sessions and 4.14 to 4.40 s on a quiet machine, so the load changes these figures by a few percent at most.

Commands, from `GridfinityCustomizers/`:

```
GRIDFINITY_BENCH=1 swift test --skip-update -c release -Xswiftc -enable-testing --no-parallel --filter VaseBuildTime
swift build -c release --skip-update --product gridfinity-vase
```

`-Xswiftc -enable-testing` lets the test target's `@testable import GridfinityModels` compile in release. Extra configurations, unvalidated so they can go beyond the limits: `GRIDFINITY_VASE_EXTRA="gx,gy,units,compartments,layer[,nozzle[,tab]];..."` (line width defaults to the larger of the layer and 0.25, tab is the raw `VaseTabStyle`, default continuous). `GRIDFINITY_EXTRA_ONLY=1` skips the standard list, `GRIDFINITY_RUNS=n` sets the run count.

"Slabs" is `slabIndices.count * (compartments - 1)`: the layer-tall boxes that tie each divider to one wall per layer (`block_divider`, lines 301 to 312). The standard list is validated, so its labels name the requested compartments and the table names the ones built. The "most slabs" rows are the validated 6x6 bins with the most slabs over layer heights 0.1 to 0.6 (steps of 0.005) and heights 2 to 12 units (steps of 0.25).

## Results at the limits (benchmark test, release)

Wall and CPU in seconds, medians of three. Line width 0.25 unless the row says otherwise.

| Configuration | Built with | Slabs | Build wall | Build CPU | Download wall | Download CPU | Triangles | 3MF (MB) | Volume (mm^3) |
|---|---|---|---|---|---|---|---|---|---|
| 1x1x6, 2 compartments (default, line 0.6) | 2 | 102 | 0.08 | 1.03 | 0.11 | 1.05 | 34,936 | 0.49 | 11914.4 |
| 2x1x6, 6 compartments, broken (line 0.6) | 6 | 510 | 0.10 | 1.24 | 0.14 | 1.26 | 46,638 | 0.60 | 26110.6 |
| 1x1x6, 3 compartments, broken, line 1.0, layer 0.6 | 3 | 118 | 0.07 | 0.84 | 0.11 | 0.96 | 40,932 | 0.56 | 21202.3 |
| 1x1x12, 3 compartments, broken, line 1.0, layer 0.1 | 3 | 1572 | 0.21 | 2.09 | 0.26 | 2.21 | 77,116 | 0.84 | 38728.5 |
| 3x3x6, 6 compartments, auto (line 0.6) | 6 | 510 | 0.11 | 1.30 | 0.15 | 1.41 | 51,154 | 0.64 | 69675.3 |
| 1x1x12, 3 compartments, layer 0.1 | 3 | 1572 | 0.22 | 2.07 | 0.27 | 2.14 | 64,504 | 0.71 | 12601.7 |
| 6x6x12, 1 compartment, layer 0.1 | 1 | 0 | 0.09 | 1.06 | 0.14 | 1.17 | 50,688 | 0.62 | 69636.4 |
| 6x6x12, 12 compartments, layer 0.1 | 4 | 2358 | 0.39 | 3.33 | 0.46 | 3.33 | 105,038 | 1.09 | 98689.7 |
| 6x6x12, 12 compartments, layer 0.1, broken | 4 | 2358 | 0.40 | 3.51 | 0.48 | 3.62 | 104,942 | 1.07 | 99305.3 |
| 6x6x12, 12 compartments, layer 0.1, line 1.0 | 4 | 2358 | 0.37 | 2.97 | 0.45 | 3.09 | 120,108 | 1.25 | 300923.7 |
| 6x6x12, 12 compartments, layer 0.1, no floor | 4 | 2364 | 0.40 | 3.13 | 0.45 | 3.18 | 82,282 | 0.87 | 80390.8 |
| 6x6x12, 12 compartments, layer 0.1, 10 bottom layers | 4 | 2337 | 0.41 | 3.29 | 0.48 | 3.31 | 104,618 | 1.07 | 140864.9 |
| 6x6, internal height 72.8 mm, 12 compartments, layer 0.1, broken (slowest in range) | 5 | 2984 | 0.49 | 4.03 | 0.57 | 4.07 | 119,556 | 1.16 | 105162.3 |
| 6x6, overall height 87.8 mm, no lip, snap (86 mm tall), 12 compartments, layer 0.1, broken | 4 | 2568 | 0.38 | 3.07 | 0.42 | 3.04 | 62,888 | 0.58 | 127897.2 |
| 6x6x12, 12 compartments, layer 0.35 (line 0.6) | 12 | 2442 | 0.30 | 2.76 | 0.38 | 2.84 | 119,056 | 1.21 | 420469.1 |
| 6x6x12, 12 compartments, layer 0.6, line 1.0 | 12 | 1419 | 0.18 | 1.74 | 0.26 | 1.89 | 97,238 | 1.05 | 686756.0 |
| Most slabs: 6x6x7, layer 0.145, continuous | 11 | 3000 | 0.39 | 3.18 | 0.46 | 3.27 | 123,194 | 1.22 | 113130.4 |
| Most slabs: 6x6x7, layer 0.145, broken | 11 | 3000 | 0.40 | 3.56 | 0.48 | 3.69 | 120,904 | 1.18 | 115182.6 |
| Most slabs with 12 compartments: 6x6x5.25, layer 0.115, continuous | 12 | 2992 | 0.40 | 3.57 | 0.49 | 3.62 | 123,784 | 1.25 | 90187.5 |
| Most slabs with 12 compartments: 6x6x5.25, layer 0.115, broken | 12 | 2992 | 0.37 | 3.51 | 0.45 | 3.59 | 120,232 | 1.18 | 92444.9 |
| Most slabs at 12 units: 6x6x12, layer 0.26, line 0.26, broken | 11 | 3000 | 0.37 | 3.47 | 0.45 | 3.50 | 121,226 | 1.18 | 202466.5 |
| Base (line 0.6) | | 0 | 0.03 | 0.32 | 0.04 | 0.34 | 9,938 | 0.14 | 2510.4 |
| Base, line 0.25 | | 0 | 0.03 | 0.34 | 0.04 | 0.36 | 9,978 | 0.14 | 958.3 |
| Base, line 1.0 | | 0 | 0.03 | 0.35 | 0.05 | 0.38 | 9,864 | 0.15 | 3919.3 |
| Base, line 1.0, layer 0.6, 10 bottom layers requested (8 built) | | 0 | 0.03 | 0.35 | 0.05 | 0.36 | 9,392 | 0.13 | 7104.2 |

The slowest row's three download runs were 4.07, 4.02 and 4.12 s.

The thinnest margins of the ranges build cleanly: the 1x1 bin with three broken tabs at line width 1.0 (the pinch's corner cut keeps 0.346 mm, the tab cutter is 1.0 mm long) has the expected bounds (41.499 mm square, 40.548 mm tall), and its 64-segment build matches OpenSCAD in the reference case `vase_1x1_div3_broken_nozzle10` (volume, bounds and symmetric difference). The same bin at 12 units and layer 0.1 also builds, with bounds of 41.499 by 41.499 by 82.548 mm.

## End to end (release executable)

CPU in seconds, the runs and their median; wall time and memory are the largest of the runs. 6x6, line 0.25, 12 compartments requested and broken tabs unless the row says otherwise.

| Download | Built with | Slabs | CPU | Median | Wall | Peak memory | Triangles | 3MF (MB) |
|---|---|---|---|---|---|---|---|---|
| Default bin | 2 | 102 | 1.19 / 1.14 / 1.09 / 1.15 / 1.08 | 1.14 | 0.16 | 132 MB | 34,936 | 0.49 |
| Internal height 72.8 mm, layer 0.1 (slowest) | 5 | 2984 | 4.04 / 4.12 / 4.14 / 4.05 / 4.11 | 4.11 | 0.60 | 341 MB | 119,556 | 1.16 |
| 12 units, layer 0.105 | 5 | 2992 | 4.10 / 3.99 / 4.07 / 4.04 / 4.00 | 4.04 | 0.58 | 339 MB | 119,760 | 1.17 |
| Internal height 72.8 mm, layer 0.1, 10 bottom layers | 5 | 2956 | 4.01 / 4.05 / 3.98 | 4.01 | 0.56 | 335 MB | 119,010 | 1.15 |
| Internal height 72.8 mm, layer 0.1, no floor | 5 | 2992 | 3.97 / 4.08 / 3.89 | 3.97 | 0.61 | 325 MB | 96,550 | 0.94 |
| Internal height 72.8 mm, layer 0.1, continuous | 5 | 2984 | 3.75 / 3.85 / 3.81 | 3.81 | 0.57 | 330 MB | 120,400 | 1.19 |
| 12 units, layer 0.1 | 4 | 2358 | 3.77 / 3.80 / 3.79 / 3.86 / 3.63 | 3.79 | 0.53 | 307 MB | 104,942 | 1.07 |
| 9 units, layer 0.115 | 7 | 3000 | 3.81 / 3.74 / 3.52 / 3.64 / 3.70 | 3.70 | 0.55 | 341 MB | 120,586 | 1.17 |
| Internal height 72.8 mm, layer 0.1, line 1.0 | 5 | 2984 | 3.67 / 3.65 / 3.66 | 3.66 | 0.54 | 356 MB | 136,166 | 1.34 |
| 12 units, layer 0.135 | 6 | 2905 | 3.57 / 3.45 / 3.61 | 3.57 | 0.49 | 328 MB | 117,418 | 1.16 |
| Overall height 87.8 mm, no lip, snap (86 mm tall), layer 0.1 | 4 | 2568 | 3.06 / 3.19 / 3.14 | 3.14 | 0.44 | 234 MB | 62,888 | 0.58 |
| 12 units, layer 0.1, 1 compartment | 1 | 0 | 1.26 / 1.25 / 1.28 | 1.26 | 0.17 | 167 MB | 50,688 | 0.62 |
| Base (defaults) | | 0 | 0.44 / 0.45 / 0.44 | 0.44 | 0.07 | 51 MB | 9,938 | 0.14 |
| Base, line 1.0, layer 0.6, 10 bottom layers requested (8 built) | | 0 | 0.47 / 0.46 / 0.48 | 0.47 | 0.07 | 52 MB | 9,392 | 0.14 |
| Base, line 0.25, layer 0.1 | | 0 | 0.44 / 0.45 / 0.35 | 0.44 | 0.07 | 52 MB | 9,978 | 0.14 |

The slowest download, 4.11 s, leaves about 18 percent under the 5 s rule. The largest download has about 136,000 triangles and 1.34 MB of 3MF, and no download needs more than about 360 MB of memory natively. The page sets no WebAssembly memory limit, so the browser's default applies.

End-to-end times at other slab counts, with the compartments requested explicitly, broken tabs and line 0.25, at 12 units unless noted:

| Download | Slabs | CPU (median of three) | Peak memory | Triangles |
|---|---|---|---|---|
| Layer 0.1, 5 compartments | 3144 | 4.29 (runs 4.27 to 4.32; a session of five gave 4.33, runs 4.22 to 4.43) | 351 MB | 123,240 |
| Internal height 74.8 mm, layer 0.1, 5 compartments | 3064 | 4.22 | 353 MB | 121,378 |
| Layer 0.12, 6 compartments | 3270 | 4.14 | 355 MB | 125,804 |
| Layer 0.125, 6 compartments | 3140 | 3.86 | 344 MB | 122,800 |
| Layer 0.15, 7 compartments | 3138 | 3.80 | 351 MB | 123,848 |
| Layer 0.2, 9 compartments | 3136 | 3.87 | 352 MB | 124,300 |
| Layer 0.245, 11 compartments | 3190 | 3.88 | 360 MB | 125,610 |
| Layer 0.27, line 0.27, 12 compartments | 3179 | 3.74 | 366 MB | 124,916 |
| Overall height 87.8 mm, no lip, snap, layer 0.135, 6 compartments | 3165 | 3.21 | 242 MB | 70,772 |
| Overall height 86.8 mm, no lip, layer 0.105, 5 compartments | 3100 | 3.41 | 240 MB | 70,268 |
| 9 units, layer 0.115, 8 compartments | 3500 | 3.99 | 379 MB | 131,460 |

The time per slab is highest at the thinnest layer: at layer 0.1, 3144 slabs take 4.3 s, where 3136 to 3190 slabs at thicker layers take 3.7 to 3.9 s. Bins without the lip are cheaper (no lip profile, about 70,000 triangles). The 3144-slab bin is the slowest of a cap of 3200 or 3500, and the 3064-slab bin of a cap of 3100.

## Without the slab cap (benchmark test, build only)

With 12 compartments at any layer height, the corner fails the rule:

| Configuration | Slabs | Wall | CPU | Volume (mm^3) |
|---|---|---|---|---|
| 6x6x12, 12 compartments, layer 0.1 | 8646 | 0.98 | 7.67 | 176193.8 |
| 6x6x12, 12 compartments, layer 0.1, broken | 8646 | 1.00 | 8.31 | 178451.3 |
| 6x6x12, 12 compartments, layer 0.1, line 1.0 (single run) | 8646 | 0.95 | 6.70 | 609485.6 |

The time follows the slab count. A 6x6x12 bin with one compartment at layer 0.1 takes 1.1 s, and the same bin with 12 compartments at layer 0.35 (2442 slabs) 2.8 s. Probes of 6x6x12 at layer 0.1 against the compartment count (release, continuous tabs, median of three, one session under load): 6 compartments (3930 slabs) 4.32 s, 7 (4716) 4.79 s, 8 (5502) 5.13 s, 10 (7074) 5.39 s. The grid and the height alone cost little, so a cap on the slabs is used instead of lowering the height, the grid or the layer minimum.

## Probes beyond the cap (benchmark test, build only, quiet machine, median of three)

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

- **Divider slabs: at most 3000** (`VaseLimits.maxSlabs`). `validated()`, after the other clamps, lowers the compartments until `slabIndices.count * (compartments - 1) <= maxSlabs`. The slowest download in range, a 6x6 bin with an internal height of 72.8 mm at layer 0.1 with five compartments and broken tabs (2984 slabs), takes 4.11 s of CPU end to end (0.60 s wall), at most 4.14 s in a single run; its build alone takes 4.03 s. That leaves about 18 percent under the 5 s rule, more than the 14 percent the standard bin keeps for the single-threaded browser build, which is slower than native. A cap of 3200 or 3500 keeps the 12-unit bin at layer 0.1 with five compartments (3144 slabs, 4.3 s median, up to 4.43 s), and a cap of 3100 the 74.8 mm bin with five (3064 slabs, 4.22 s): both at or too close to that margin. A cap of 4000 would also pass natively (its slowest bin, six compartments at 12 units, builds in 4.70 to 4.83 s) but with only 3 to 6 percent to spare, and at 4500 a 12-unit bin with 4488 slabs builds in 5.0 s. Tall bins with thin layers therefore allow fewer compartments: at 12 units and layer 0.1, four.
- **Compartments: 1...12, at most 3 per cell.** 12 compartments build in range wherever the slab cap allows them (2.8 s at 12 units and layer 0.35, 3.6 s at the cap).
- **Grid: 1...6 cells per axis, height 2 to 12 units** (the millimeter ranges follow from the units). Neither sets the time without dividers: 6x6x12 with one compartment at layer 0.1 takes 1.1 s to build and 1.3 s to download. The tallest bin, Overall height 87.8 mm without the lip and snapped to 86 mm, downloads in 3.1 s.
- **Layer height: 0.1...0.6 mm.** The thin layers are kept; the slab cap limits their cost.
- **Bottom layers: 0...10, a floor of at most 5 mm** (`VaseLimits.maxFloor`). The floor limit is for the base's geometry, not the time: every base downloads in under 0.5 s.
- **Line width: 0.25...1.0 mm.** Line width 1.0 is the cheapest at a given slab count (3.09 s at 2358 slabs, against 3.62 s at line 0.25), with the most triangles (136,000 at 2984 slabs).
- **Base:** 0.32 to 0.35 s to build and under 0.5 s to download for every line width; no limit needed for the time.

## Segmentation

The page uses Cadova's default segmentation, as the baseplate, the lidded bin and the standard bin do; the times above were measured with it.
