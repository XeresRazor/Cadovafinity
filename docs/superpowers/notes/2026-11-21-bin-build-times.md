# Standard bin build times (native)

Date: 2026-11-21. Machine: Apple M4 Max, 16 cores (`sysctl -n machdep.cpu.brand_string`). Toolchain: Swift 6.4.1. Build: release (`-c release -Xswiftc -enable-testing`) for the limits, debug recorded alongside.

## Method

`GridfinityCustomizers/Tests/GridfinityModelsTests/BinBuildTimeTests.swift` (opt-in). Each run builds `BinDesign(configuration).geometry(fillets: BinDesign.productionFillets)`, which is `productionGeometry()`, in a fresh `ModelFileGenerator.evaluate` that measures bounds and volume, so the whole tree is evaluated. Wall time is `ContinuousClock`; CPU time is the process's user plus system time over the same run (`GridfinityTestSupport.processCPUSeconds`). Median of three runs, serialized (`--no-parallel`). The runs agree within a few percent, so no run was served from a cache.

The rule: every configuration in range builds natively in under 5 s of CPU time in a release build. The page builds in WebAssembly on one thread, so CPU time, not wall time, is the guide (Manifold spreads a native build over the cores, which wall time hides). The release build is the one that counts: the WebAssembly customizer is built in release, and the exact Minkowski fillets run our own Swift hull filtering, which is about 15 to 20 times slower in debug.

CPU time overstates the single-threaded work somewhat: even the 1x1x2 bin, 0.04 s of wall time, shows 0.4 s of CPU, which is the thread pool's idle spinning. That error is on the conservative side.

Commands, from `GridfinityCustomizers/`:

```
GRIDFINITY_BENCH=1 swift test --skip-update -c release -Xswiftc -enable-testing --no-parallel --filter BinBuildTime
GRIDFINITY_BENCH=1 swift test --skip-update --no-parallel --filter BinBuildTime
```

Extra configurations, unvalidated so they can go beyond the limits: `GRIDFINITY_BIN_EXTRA="gx,gy,gz,divx,divy[,tab,hole,basediv,interior,scoop,orientation];..."` (raw values; interior 0 compartments, 1 vertical cylinders of diameter 15 with divx by divy cylinders, 2 solid; defaults auto tabs, refined holes, auto base division, compartments, scoop 1, vertical). `GRIDFINITY_BIN_EXTRA_ONLY=1` skips the standard list, `GRIDFINITY_RUNS=n` sets the run count, and `GRIDFINITY_BIN_FILLETS=offset` or `exact:N` replaces the production fillets.

Settings in production: fillets `FilletSettings(construction: .exact, segments: 45)` (the spike's decision, re-checked below), Cadova's default segmentation (the phase 1 decision, as the baseplate and the lidded bin), default wall corners (`cornerSegments` nil).

## Results at the chosen limits

The standard list, validated (the corners use the maxima of `BinLimits`). Wall and CPU in seconds, medians of three; runs are wall/CPU.

| Configuration | Release wall | Release CPU | Release runs | Debug wall | Debug CPU | Volume (mm^3) |
|---|---|---|---|---|---|---|
| 1x1x2, 1 compartment | 0.04 | 0.44 | 0.05/0.52 0.04/0.44 0.04/0.43 | 0.11 | 0.55 | 13894.6 |
| 3x2x6, 1 compartment (page default) | 0.06 | 0.56 | 0.06/0.58 0.06/0.55 0.06/0.56 | 0.26 | 1.00 | 101433.4 |
| 3x2x6 solid, refined holes (original default) | 0.03 | 0.42 | 0.03/0.42 0.03/0.42 0.03/0.42 | 0.03 | 0.41 | 430631.8 |
| 6x6x6, 2 x 2 compartments, auto tabs | 0.10 | 1.23 | 0.10/1.31 0.10/1.23 0.09/1.18 | 0.56 | 6.06 | 516727.5 |
| 6x6x6, 3 x 3 compartments, center tabs | 0.17 | 2.13 | 0.17/2.15 0.17/2.13 0.17/2.13 | 1.54 | 20.64 | 576442.9 |
| 6x6x6, 6 x 6 compartments | 0.21 | 2.65 | 0.21/2.76 0.21/2.63 0.21/2.65 | 2.67 | 38.08 | 797422.1 |
| 6x6x12, 8 x 8 compartments, refined holes | 0.24 | 3.22 | 0.25/3.29 0.24/3.22 0.24/3.22 | 3.20 | 40.70 | 1670020.5 |
| 6x6x12, 8 x 8 compartments, no tabs, base division 2 x 2, slit holes (slowest in range) | 0.38 | 4.32 | 0.39/4.43 0.37/4.32 0.38/4.25 | 3.78 | 49.92 | 1461544.6 |
| 6x6x12, 8 x 8 compartments, base division 2 x 2, magnet holes | 0.36 | 4.09 | 0.36/4.10 0.36/4.05 0.36/4.09 | 3.37 | 48.70 | 1635819.5 |
| 6x6x6, 12 x 12 vertical cylinders, diameter 15, base division 2 x 2 | 0.27 | 2.31 | 0.27/2.31 0.27/2.33 0.27/2.31 | 0.27 | 2.38 | 2470905.5 |
| 6x6x6 solid, base division 2 x 2, slit holes | 0.13 | 1.38 | 0.14/1.38 0.13/1.37 0.13/1.40 | 0.14 | 1.38 | 2557012.2 |

Debug costs the same as release where no compartment fillets are built (solid and cylinder bins): Manifold is the same in both, and the difference is the Swift Minkowski code.

## The corner with the limits of Task 7 (release)

With the ranges the configuration started with (12 compartments per axis, base division up to 4), the corner fails the rule:

| Configuration | Wall | CPU | Volume (mm^3) |
|---|---|---|---|
| 6x6x12, 12 x 12 compartments, refined holes | 0.40 | 5.01 | 2192708.4 |
| 6x6x12, 12 x 12 compartments, base division 4 x 4, magnet holes | 1.10 | 10.10 | 2070117.7 |
| 6x6x6 solid, base division 4 x 4, slit holes (576 feet) | 0.47 | 4.39 | 2468622.6 |
| 6x6x6, 12 x 12 vertical cylinders, diameter 15 | 0.16 | 1.47 | 2505106.5 |

Tab styles and holes on 6x6x12 with 12 x 12 compartments (single runs): full 5.34, auto 4.98, left 5.05, center 4.88, right 4.84, none 5.34 s CPU; holes none 4.65, magnet 4.74, magnet and screw 4.97, slit 4.91, refined 5.01. Every hole style costs the same with base division 4 (3.7 to 4.4 s solid, equal volumes): sub-divided feet get no holes (Q4). The cost of the compartments and of the feet adds up.

## Fillet setting, re-checked

The spike's table applied to the corner with real cutters: (a) at 45 segments misses the rule at 12 x 12 (5.01 s). The next row, (b) the 3D round offset, is far slower on the same corner: 37.31 s CPU (3.41 s wall) with auto tabs and 40.33 s with full tabs, against 5.0 to 5.3 s for (a). No row below holds, so `productionFillets` stays `FilletSettings(construction: .exact, segments: 45)` and the limits come down.

## Lowering the limits (release, median of three)

Order from the plan: the compartment maximum (not below 6), the cylinder maximum (not below 6), the base division choices (drop 4, then 3), the grid maximum (not below 4).

Base division 4 cannot hold with compartments: at the compartment floor of 6 x 6 it still takes 7.91 s CPU (6x6x12, full tabs, slit holes), and with 6 x 6 cylinders 5.99 s. Base division 3 at 6 x 6 compartments takes 5.16 s (full tabs) and 4.93 s (no tabs). So both 4 and 3 are dropped, and the compartment maximum is then the largest count that holds with base division 2:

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

Cylinders with base division 2 (6x6x12): 12 x 12 vertical 2.49 s, along X 2.05 s, along Y 3.45 s.

## Probes one step beyond each limit (release, median of three)

| Probe | Wall | CPU | Volume (mm^3) |
|---|---|---|---|
| 9 x 9 compartments (6x6x12, no tabs, base division 2, slit holes) | 0.41 | 4.68 | 1580166.2 |
| Base division 3 (6x6x12, 8 x 8 compartments, no tabs, slit holes) | 0.64 | 5.92 | 1415074.8 |
| Grid 6.5 x 6.5 (12 units, 8 x 8 compartments, no tabs, base division 2) | 0.42 | 4.60 | 1620147.5 |
| Height 13 units (6x6, 8 x 8 compartments, no tabs, base division 2) | 0.38 | 4.21 | 1613212.6 |
| 13 x 13 cylinders (6x6x12, vertical, base division 2) | 0.30 | 2.57 | 5122485.0 |
| 13 x 13 cylinders along X (6x6x12, base division 2) | 0.22 | 2.10 | 5122485.0 |
| 6.5 x 6.5 grid, 12 x 12 cylinders (12 units, base division 2) | 0.32 | 2.73 | 6022578.8 |

## Limits chosen

- **Compartments per axis: 1...8** (at most 4 per grid cell, Q28, unchanged). The slowest bin in range, 6x6x12 with 8 x 8 compartments, no tabs, base division 2 and slit holes, takes 4.32 s CPU (0.38 s wall) in release. 9 x 9 takes 4.68 s and 10 x 10 5.16 s. 9 would pass the native rule by 6 percent, but the browser builds on one thread and slower than native, so the limit keeps a 14 percent margin.
- **Base division: Auto, 1 and 2** (`BinLimits.baseDivision = .two`; the page's choice is `BinBaseDivision`). Every foot is a separate solid: base division 4 is 576 feet on a 6x6 bin (4.4 s CPU solid, 10.1 s with 12 x 12 compartments) and base division 3 still takes 5.9 s with 8 x 8 compartments and 5.2 s at 6 x 6. `validated()` lowers 3 and 4 to 2; the design itself still builds them, as the original does.
- **Cylinders per axis: 1...12** (unchanged). The slowest in range is 3.45 s (12 x 12 along Y, base division 2); 13 x 13 takes 2.6 s, so the count is a usability bound, not a time bound.
- **Grid: 0.5...6 cells per axis** (unchanged). Not raised above 6 by the plan's rule; 6.5 x 6.5 would still pass at 4.60 s.
- **Height: 2 to 12 units, 6.8 to 76.8 mm internal, 14 to 84 mm overall** (unchanged). The height hardly changes the time (13 units 4.21 s against 12 units 4.32 s in the slowest case).

The order of the plan was applied as far as it constrains: the compartment and cylinder maxima were lowered to their floors (6) first, and base division 4 and 3 still failed there, so both were dropped. With them gone, both maxima were raised again to the largest values that hold with base division 2, since the earlier lowering was forced only by base divisions 3 and 4.
