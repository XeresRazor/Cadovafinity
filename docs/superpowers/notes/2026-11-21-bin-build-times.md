# Standard bin build times (native)

Date: 2026-11-21. Machine: Apple M4 Max, 16 cores (`sysctl -n machdep.cpu.brand_string`). Toolchain: Swift 6.4.1. Build: release (`-c release -Xswiftc -enable-testing`) for the limits, debug recorded alongside.

## Method

`GridfinityCustomizers/Tests/GridfinityModelsTests/BinBuildTimeTests.swift` (opt-in). Each case is timed two ways, each in a fresh generator, so no run is served from a cache:

- build: `BinDesign(configuration).geometry(fillets: BinDesign.productionFillets)`, which is `productionGeometry()`, in a fresh `ModelFileGenerator.evaluate` that measures bounds and volume, so the whole tree is evaluated;
- download: what the page does for a download, `ModelFileGenerator.build` of the model "Bin" (the geometry in the part "Bin", as `gridfinity-bin` builds it) into a 3MF, then its `data()`.

Wall time is `ContinuousClock`; CPU time is the process's user plus system time over the same run (`GridfinityTestSupport.processCPUSeconds`). Median of three runs, serialized (`--no-parallel`). The runs agree within a few percent.

The rule: every configuration in range builds and downloads natively in under 5 s of CPU time in a release build, and the limits keep the slowest in range at about 4.3 s, a 14 percent margin. The page builds in WebAssembly on one thread, so CPU time, not wall time, is the guide (Manifold spreads a native build over the cores, which wall time hides). The release build is the one that counts: the WebAssembly customizer is built in release, and the exact Minkowski fillets run our own Swift hull filtering, which is about 15 to 20 times slower in debug. In a release build the benchmark fails when a case of the standard list reaches 5 s.

CPU time overstates the single-threaded work somewhat: even the 1x1x2 bin, 0.05 s of wall time, shows 0.3 to 0.4 s of CPU, which is the thread pool's idle spinning. That error is on the conservative side.

Commands, from `GridfinityCustomizers/`:

```
GRIDFINITY_BENCH=1 swift test --skip-update -c release -Xswiftc -enable-testing --no-parallel --filter BinBuildTime
GRIDFINITY_BENCH=1 swift test --skip-update --no-parallel --filter BinBuildTime
```

Extra configurations, unvalidated so they can go beyond the limits:

- `GRIDFINITY_BIN_EXTRA="gx,gy,gz,divx,divy[,tab,hole,basediv,interior,scoop,orientation];..."` (raw values; interior 0 compartments, 1 vertical cylinders of diameter 15 with divx by divy cylinders, 2 solid; defaults auto tabs, refined holes, auto base division, compartments, scoop 1, vertical);
- `GRIDFINITY_BIN_CYL="gx,gy,gz,cdivx,cdivy,diameter,height,depth[,orientation,basediv,hole];..."` (cylinder bins; orientation 0 along X, 1 along Y, 2 vertical; defaults vertical, auto base division, slit holes).

`GRIDFINITY_BIN_EXTRA_ONLY=1` skips the standard list, `GRIDFINITY_RUNS=n` sets the run count, `GRIDFINITY_BIN_MODE=build` or `download` times only one of the two, and `GRIDFINITY_BIN_FILLETS=offset` or `exact:N` replaces the production fillets.

Settings in production: fillets `FilletSettings(construction: .exact, segments: 45)` (the spike's decision, re-checked below), Cadova's default segmentation (as the baseplate and the lidded bin), default wall corners (`cornerSegments` nil).

## Results at the chosen limits (release)

The standard list, validated (the corners use the maxima of `BinLimits`). CPU and wall in seconds, medians of three. Volumes in mm^3.

| Configuration | Build wall | Build CPU | Download wall | Download CPU | Volume |
|---|---|---|---|---|---|
| 1x1x2, 1 compartment | 0.05 | 0.30 | 0.08 | 0.37 | 13894.6 |
| 3x2x6, 1 compartment (page default) | 0.08 | 0.43 | 0.11 | 0.49 | 101433.4 |
| 3x2x6 solid, refined holes (original default) | 0.04 | 0.29 | 0.09 | 0.37 | 430631.8 |
| 6x6x6, 2 x 2 compartments, auto tabs | 0.14 | 1.12 | 0.22 | 1.22 | 516727.5 |
| 6x6x6, 3 x 3 compartments, center tabs | 0.22 | 2.05 | 0.31 | 1.98 | 576442.9 |
| 6x6x6, 6 x 6 compartments | 0.28 | 2.58 | 0.45 | 2.56 | 797422.1 |
| 6x6x12, 8 x 8 compartments, refined holes | 0.34 | 3.12 | 0.76 | 3.07 | 1670020.5 |
| 6x6x12, 8 x 8 compartments, no tabs, base division 2 x 2, slit holes (slowest in range) | 0.50 | 4.29 | 0.70 | 4.10 | 1461544.6 |
| 6x6x12, 8 x 8 compartments, base division 2 x 2, magnet holes | 0.46 | 4.02 | 0.69 | 4.05 | 1635819.5 |
| 6x6x12, 10 x 10 cylinders, diameter 10, height 80, recess 30, vertical, base division 2 x 2, slit holes | 0.45 | 3.30 | 0.63 | 3.85 | 2967900.1 |
| 6x6x12, 10 x 10 cylinders, diameter 20, height 80, recess 30, vertical, base division 2 x 2, slit holes | 0.48 | 3.14 | 0.63 | 3.48 | 1848149.7 |
| 6x6x12, 4 x 8 cylinders, diameter 15, height 80, recess 30, along Y, base division 2 x 2, slit holes | 0.50 | 2.96 | 0.59 | 3.43 | 3252458.2 |
| 6x6x12, 5 x 10 cylinders, diameter 10, height 80, recess 30, along X, base division 2 x 2, slit holes | 0.51 | 2.61 | 0.55 | 3.00 | 3242603.5 |
| 6x6x12, 10 x 10 cylinders, diameter 20, height 20, recess 30, along Y, base division 2 x 2, slit holes | 0.35 | 3.11 | 0.49 | 3.52 | 2946962.6 |
| 6x6x12, 5 x 10 cylinders, diameter 30, height 80, recess 30, along X, base division 2 x 2, slit holes | 0.31 | 2.99 | 0.43 | 3.25 | 2522826.9 |
| 6x6x12, 10 x 5 cylinders, diameter 40, height 80, recess 40, along Y, base division 2 x 2, slit holes | 0.23 | 2.49 | 0.35 | 2.62 | 1544504.3 |
| 6x6x12, 5 x 10 cylinders, diameter 40, height 80, recess 1, along X, auto division, refined holes | 0.15 | 1.66 | 0.24 | 1.87 | 4022058.8 |
| 6x6x6 solid, base division 2 x 2, slit holes | 0.14 | 1.36 | 0.23 | 1.50 | 2557012.2 |

A second run of the same list gave the same picture (slowest compartment bin 4.27 s build and 4.07 s download, slowest cylinder bin 3.90 s download). The download adds 0.2 to 0.6 s of CPU to the build for cylinder bins; for compartment bins the two take about the same time.

Debug, build only (the compartment rows above): 0.55 s for 1x1x2, 1.00 s for the page default, 6.06 s for 2 x 2 compartments, 20.64 s for 3 x 3, 38.08 s for 6 x 6, 40.70 s, 49.92 s and 48.70 s for the three 8 x 8 rows. Debug costs the same as release where no compartment fillets are built (solid and cylinder bins): Manifold is the same in both, and the difference is the Swift Minkowski code.

Memory and the browser were not measured by the benchmark. Measured once with `/usr/bin/time -l` on the release `gridfinity-bin`, the slowest compartment bins (6x6x12, 8 x 8, base division 2, slit holes) peak at 873 MB (no tabs) and 912 MB (auto tabs) of resident memory natively, with a 3MF of 328k triangles (26.3 MB uncompressed, 3.9 MB zipped); cylinder corners peak at 600 to 733 MB, and the default bin at 117 MB with 41k triangles (0.57 MB). Nothing was timed or measured in a browser.

## Cylinders (release, download CPU)

The cost of a cylinder bin follows the number of cylinders and, for cylinders along X or Y, the number of pairs that overlap on their common axis: cylinders `2 * ch` long, `(gridx_mm - 2) / cdivx` apart, overlap their neighbors `k` places away when `k` spacings are under the length, and each such pair is one more boolean between coaxial cylinders (`BinDesign.overlappingCylinderPairs`). The diameter, the recess and the holes matter less.

Sweep on 6x6x12 with base division 2 and slit holes, height 80 and recess 30 unless stated, all within the limits (10 per axis, at most 100 overlapping pairs):

| Cylinders | Slowest configuration | Download CPU |
|---|---|---|
| 10 x 10 vertical, diameter 3, 5, 8, 10, 12, 15, 20, 30, 40 | diameter 12 | 2.57 to 3.89 |
| 10 x 10 vertical, diameter 10, recess 0, 1, 30, 80 | recess 1 | 1.89 to 3.88 |
| 10 x 10 vertical, diameter 10, height 1, 20, 40, 80 | height 80 | 2.62 to 3.88 |
| 10 x 10 vertical, diameter 10, base division Auto, 1, 2; holes none, magnet, magnet and screw, slit, refined | base division 2, slit holes | 3.37 to 3.88 |
| 5 x 10 along X and 10 x 5 along Y (90 pairs), diameter 10 to 40 | 10 x 5 along Y, diameter 20 | 2.65 to 3.59 |
| 4 x 8 along Y and 8 x 4 along X (100 pairs each), diameter 10 to 40 | 4 x 8, diameter 40 | 3.15 to 3.55 |
| 10 x 10 along X or Y, height 12.6, 13 and 20 (90 pairs), diameter 10 to 40 | along Y, height 20, diameter 20 | 2.90 to 3.58 |
| 3 x 10 along X and 10 x 3 along Y, diameter 10 to 40 | | 1.61 to 2.07 |

Probes beyond the limits (unvalidated, two runs):

| Probe (6x6x12, base division 2, slit holes, height 80, recess 30) | Overlapping pairs | Download CPU |
|---|---|---|
| 11 x 11 vertical, diameter 10 | 0 | 4.16 to 4.38 |
| 12 x 12 vertical, diameter 10 | 0 | 4.51 to 4.56 |
| 6 x 10 along X, diameter 10 | 120 | 3.59 to 3.73 |
| 7 x 7 along Y, diameter 15 | 126 | 3.83 to 4.01 |
| 8 x 8 along Y, diameter 15 | 200 | 4.94 to 5.12 |
| 12 x 12 along X, diameter 10 | 672 | 9.07 to 9.29 |

## Wider ranges (release)

With 12 compartments per axis and base division up to 4, the corner fails the rule:

| Configuration | Wall | CPU | Volume (mm^3) |
|---|---|---|---|
| 6x6x12, 12 x 12 compartments, refined holes | 0.40 | 5.01 | 2192708.4 |
| 6x6x12, 12 x 12 compartments, base division 4 x 4, magnet holes | 1.10 | 10.10 | 2070117.7 |
| 6x6x6 solid, base division 4 x 4, slit holes (576 feet) | 0.47 | 4.39 | 2468622.6 |

Tab styles and holes on 6x6x12 with 12 x 12 compartments (single runs): full 5.34, auto 4.98, left 5.05, center 4.88, right 4.84, none 5.34 s CPU; holes none 4.65, magnet 4.74, magnet and screw 4.97, slit 4.91, refined 5.01. Every hole style costs the same with base division 4 (3.7 to 4.4 s solid, equal volumes): sub-divided feet get no holes (Q4). The cost of the compartments and of the feet adds up.

## Fillet setting, re-checked

The spike's table applied to the corner with real cutters: (a) at 45 segments misses the rule at 12 x 12 (5.01 s). The next row, (b) the 3D round offset, is far slower on the same corner: 37.31 s CPU (3.41 s wall) with auto tabs and 40.33 s with full tabs, against 5.0 to 5.3 s for (a). No row below holds, so `productionFillets` is `FilletSettings(construction: .exact, segments: 45)` and the limits come down instead.

## Compartments and base division (release, build CPU, median of three)

Base division 4 cannot hold with compartments: at 6 x 6 compartments it takes 7.91 s CPU (6x6x12, full tabs, slit holes). Base division 3 at 6 x 6 compartments takes 5.16 s (full tabs) and 4.93 s (no tabs). So both 4 and 3 are left out, and the compartment maximum is the largest count that holds with base division 2:

| 6x6x12, slit holes | Base division 3 | Base division 2 | Auto (1 per cell) |
|---|---|---|---|
| 12 x 12, full tabs | 7.54 | 5.79 | 5.34 (single run, refined holes) |
| 11 x 11, full tabs | 7.09 | | |
| 10 x 10, full tabs | 6.66 | 4.92 | 4.28 |
| 10 x 10, no tabs | 6.63 | 5.16 | |
| 9 x 9, full tabs | 6.25 | 4.49 | 3.89 |
| 9 x 9, no tabs | 6.11 | 4.70 | |
| 8 x 8, full tabs | 5.82 | 4.10 | 3.47 |
| 8 x 8, no tabs | 5.72 | 4.27 | |
| 6 x 6, full tabs | 5.16 | | |
| 6 x 6, no tabs | 4.93 | | |

With base division 2 and 8 x 8 compartments the tab style and holes move the time by under 7 percent (auto 4.12, center 4.09, magnet 4.00, refined 4.03, no tabs 4.27). Without a scoop it is faster (2.87 s). The auto division of a half-cell grid (2 per cell) is cheaper than base division 2: 5.5 x 5.5 with 8 x 8 compartments takes 3.73 s.

## Probes one step beyond each limit (release, build CPU, median of three)

| Probe | Wall | CPU | Volume (mm^3) |
|---|---|---|---|
| 9 x 9 compartments (6x6x12, no tabs, base division 2, slit holes) | 0.41 | 4.68 | 1580166.2 |
| Base division 3 (6x6x12, 8 x 8 compartments, no tabs, slit holes) | 0.64 | 5.92 | 1415074.8 |
| Grid 6.5 x 6.5 (12 units, 8 x 8 compartments, no tabs, base division 2) | 0.42 | 4.60 | 1620147.5 |
| Height 13 units (6x6, 8 x 8 compartments, no tabs, base division 2) | 0.38 | 4.21 | 1613212.6 |

## Limits chosen

- **Compartments per axis: 1...8**, at most 4 per grid cell (Q28), and along Y at most 2 per grid cell under a tab that spans the compartment with a scoop (Q30, a usability limit, not a time limit). The slowest bin in range, 6x6x12 with 8 x 8 compartments, no tabs, base division 2 and slit holes, takes 4.29 s CPU to build (0.50 s wall) and 4.10 s to download in release. 9 x 9 takes 4.68 s and 10 x 10 5.16 s. 9 would pass the native rule by 6 percent, but the browser builds on one thread and slower than native, so the limit keeps a 14 percent margin.
- **Base division: Auto, 1 and 2** (`BinLimits.baseDivision = .two`; the page's choice is `BinBaseDivision`). Every foot is a separate solid: base division 4 is 576 feet on a 6x6 bin (4.4 s CPU solid, 10.1 s with 12 x 12 compartments) and base division 3 takes 5.9 s with 8 x 8 compartments and 5.2 s at 6 x 6. `validated()` lowers 3 and 4 to 2; the design builds them, as the original does.
- **Cylinders per axis: 1...10, with at most 100 overlapping pairs** (`BinLimits.cylinders`, `BinLimits.maxOverlappingCylinderPairs`). `validated()` lowers the count along the cylinders' axis until at most 100 pairs overlap. The slowest cylinder bin in range takes 3.90 s CPU to download (10 x 10 vertical, diameter 10, base division 2, slit holes). 11 x 11 vertical takes up to 4.38 s and 8 x 8 along Y with 200 pairs up to 5.12 s.
- **Grid: 0.5...6 cells per axis.** 6 x 6 (252 mm) is about the largest common bed; 6.5 x 6.5 would pass at 4.60 s.
- **Height: 2 to 12 units, 6.8 to 76.8 mm internal, 14 to 84 mm overall.** The height hardly changes the time (13 units 4.21 s against 12 units 4.32 s in the slowest case, build CPU).

## Alternatives considered

- Lowering the compartment and cylinder maxima to 6 first, as the plan's order suggests, and keeping base division 3 or 4: base division 4 and 3 miss the rule even at 6 x 6 compartments (7.91 s and 5.16 s), so the base division choices are what has to go. Without them, 8 compartments per axis hold with base division 2, so the compartment maximum is 8.
- 12 cylinders per axis without an overlap limit: 12 x 12 along X, 160 mm long (672 pairs), takes up to 9.29 s CPU to download, and 12 x 12 vertical up to 4.56 s.
- A cylinder limit tied to the diameter: the sweep shows the diameter changes the time by up to 1.3 s, while the number of overlapping pairs takes it from 3.6 s to 9.3 s.
