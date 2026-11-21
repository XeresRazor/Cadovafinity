# Lite bin build times (native)

Date: 2026-11-21. Machine: Apple M4 Max, 16 cores (`sysctl -n machdep.cpu.brand_string`). Toolchain: Swift 6.4.1. Build: release (`-c release -Xswiftc -enable-testing`) for the limits and the tall cut, debug recorded alongside.

The machine was shared while these were measured (load average 4 to 14 on 16 cores). As a check, the standard bin's slowest case (6x6x12, 8 x 8 compartments, no tabs, base division 2, slit holes) measured 4.35 s build CPU in the same session, against 4.29 s in its own note.

## Method

`GridfinityCustomizers/Tests/GridfinityModelsTests/LiteBuildTimeTests.swift` (opt-in). Each case is timed two ways, each in a fresh generator, so no run is served from a cache:

- build: `LiteDesign(configuration).geometry(fillets: LiteDesign.productionFillets, tallCut:)` in a fresh `ModelFileGenerator.evaluate` that measures bounds and volume, so the whole tree is evaluated;
- download: what the page does for a download, `ModelFileGenerator.build` of the model "Lite bin" (the geometry in the part "Lite bin", as `gridfinity-lite` writes it) into a 3MF, then its `data()`.

Wall time is `ContinuousClock`; CPU time is the process's user plus system time over the same run (`GridfinityTestSupport.processCPUSeconds`), the guide to a single-threaded browser build. Medians of five runs unless stated, serialized (`--no-parallel`). In a release build the benchmark fails when a case of the standard list reaches 5 s.

The rule: every configuration in range builds and downloads natively in under 5 s of CPU time in a release build. The rule is provisional: 5 s of native CPU time stands in for the browser's single-threaded WebAssembly build, whose timings are pending.

Commands, from `GridfinityCustomizers/`:

```
GRIDFINITY_BENCH=1 swift test --skip-update -c release -Xswiftc -enable-testing --no-parallel --filter LiteBuildTime
GRIDFINITY_BENCH=1 GRIDFINITY_RUNS=1 swift test --skip-update --no-parallel --filter LiteBuildTime
```

`GRIDFINITY_LITE_TALLCUT=cutters` or `prism` replaces each case's `LiteDesign.productionTallCut`; each line names the tall cut it used. `GRIDFINITY_LITE_EXTRA="gx,gy,gz,divx,divy[,tab,hole,basediv,bottom,corners,lip];..."` adds unvalidated cases (raw values; defaults auto tabs, no holes, auto division, bottom 1, Only corners off, regular lip), `GRIDFINITY_LITE_EXTRA_ONLY=1` skips the standard list, `GRIDFINITY_LITE_MODE=build` or `download` times only one of the two, `GRIDFINITY_RUNS=n` sets the run count and `GRIDFINITY_LITE_OUTPUT=path` keeps the last 3MF. The run ends with the process's peak resident memory.

Settings in production: fillets `LiteDesign.productionFillets`, which is the standard bin's `BinDesign.productionFillets` (`FilletSettings(construction: .exact, segments: 45)`), Cadova's default segmentation (as the standard bin), and the tall cut `LiteDesign.productionTallCut`: `.prism` where the tall cutters are their main piece in the hollow's height range (`LiteDesign.tallCuttersAreMainPieces`), `.cutters` on shallower compartments (see "The tall cut").

## Where the time goes

The lite bin builds the filleted compartment cutters twice (the bin's and the tall bin's), the feet twice (the base and the shrunken core, each with its holes) and three large booleans. Each foot is a separate solid, so the cost follows the number of feet as well as the number of compartments:

- a half cell grid has two feet per cell along that axis with Auto (as in the original), so 3.5 x 3.5 has 49 feet and is slower than 4 x 4 (16 feet);
- base division 2 quadruples the feet;
- holes add most on many feet (slit holes are the slowest style, magnet holes the fastest);
- the thickest floor (5 mm) is the slowest floor, about 10 percent over 1 mm;
- the tab style, the lip style and the height change the time by under 5 percent.

The 1x1x2 bin already takes 0.8 s of CPU (0.06 s wall), against 0.4 s for the standard bin's: CPU time includes the thread pool's idle spinning, so it overstates the single-threaded work, on the conservative side.

Sweep at 6x6x12 with 8 x 8 compartments and auto division (`.prism`, build CPU, single runs): holes none 5.73, magnet 7.24, magnet and screw 8.07, slit 8.31 s; Only corners with styles 1 to 3 5.24 to 5.46 s; tab styles with slit holes 8.10 to 8.31 s; bottom 0.4, 1 and 5 with slit holes 8.03, 8.31 and 7.54 s; lip styles 1 and 2 8.17 and 8.10 s; heights 2, 6 and 12 units 8.14, 8.16 and 8.31 s.

## The tall cut

Both tall cuts match the same references (Task 4). Release, the standard list at the chosen limits, medians of five, CPU in seconds:

| Configuration | `.prism` build | `.prism` download | `.cutters` build | `.cutters` download |
|---|---|---|---|---|
| 1x1x2, 1 x 1 | 0.75 | 0.79 | 0.79 | 0.83 |
| 3x3x6, 2 x 2 (page and original default) | 1.56 | 1.55 | 1.70 | 1.72 |
| 4x4x6, 1 x 1 | 1.59 | 1.75 | 1.70 | 1.77 |
| 4x4x6, 2 x 2, auto tabs | 1.83 | 1.93 | 2.05 | 2.13 |
| 4x4x6, 3 x 3, center tabs | 2.46 | 2.57 | 3.20 | 3.03 |
| 4x4x12, 4 x 4, auto tabs | 2.21 | 2.31 | 2.57 | 2.58 |
| 4x4x12, 4 x 4, no tabs, slit holes, base division 1 | 3.35 | 3.73 | 3.89 | 4.15 |
| 4x4x12, 4 x 4, magnet holes, base division 1, bottom 0.4 | 2.70 | 3.10 | 3.29 | 3.36 |
| 4x4x12, 4 x 4, slit holes, only corners | 2.33 | 2.31 | 2.78 | 2.80 |
| 4x4x2, 4 x 4 (no tabs) | 2.05 | 2.28 | 2.59 | 2.55 |
| 4x4, internal 76.8 mm snapped, no lip (same height), 4 x 4 | 2.24 | 2.21 | 2.50 | 2.40 |
| 4x4x12, 4 x 4, slit holes, bottom 5 | 3.13 | 3.36 | 3.57 | 3.63 |
| 3.5x3.5x12, 4 x 4, slit holes (half cells) | 4.23 | 4.43 | 4.69 | 4.70 |
| 3.5x3.5x12, 4 x 4, slit holes, bottom 5 (half cells, slowest in range) | 4.71 | 4.89 | 5.23 | 5.21 |
| 3.5x3.5x12, 4 x 4, slit holes, only corners, bottom 5 (half cells) | 4.57 | 4.86 | 5.02 | 5.21 |
| 3.5x3.5x12, 4 x 4, full tabs, no holes, bottom 5 (half cells) | 4.49 | 4.78 | 4.86 | 5.08 |

Wall times of the `.prism` rows: 0.06 to 0.40 s build, 0.09 to 0.53 s download. Volumes are equal for both tall cuts in every row, since every compartment in this list is at least 35 mm deep.

`.prism` is the faster: on the slowest case its download takes 4.89 s CPU against 5.21 s for `.cutters` (6 percent less, over the 5 percent that would keep `.cutters`), and its build 4.71 s against 5.23 s. The same holds at the standard bin's limits (below): 11.46 s against 12.27 s on the slowest case.

`.prism` is the same solid as `.cutters` only where each tall cutter is its main piece inside the hollow's height range. Under tabs the piece behind the tab (`fillet_cutter(1)`) has the profile length `ylen - v_cut_tab`, less `v_cut_lip` in the front row; under `2 r_f2 + 0.1` its hull leans past the compartment's front face into the divider inside the hollow. `LiteDesign.tallCuttersAreMainPieces` computes that lean against the free depth in front of the piece (none behind the front row, `v_cut_lip` in it), with the lean at the hollow's top (22.95 / 131.2 of the lean at the top of the 135 mm tall bin) for a piece shorter than `2 r_f2`: compartments at least 19.9 mm deep with more than one row, 12.13 mm with one, and any depth without tabs. In range that sends the bins with 2 or more rows and 2 or more compartments per cell along Y (19.5 mm deep and less) to `.cutters`. A release sweep of the hollow (`hollowA`) at 6 units over every in-range depth and count along Y (half a cell to 4 cells, 1 to 4 rows) under Full, None (1 cell wide), Auto, Center and Left (2 cells wide, partial tabs) built both tall cuts: in all 150 the two volumes are equal exactly where the predicate allows `.prism`. On the review's bins `.prism` gives 3.1 percent more volume on 1x1x12 with 4 x 4 Auto, 5.4 percent on 1x1x6 with 4 x 4 Full, 15 percent on 4x1x6 with 1 x 4 Center and 0.14 percent on 1x1x6 with 1 x 2, where the original and `.cutters` agree.

`LiteDesign.productionTallCut` is therefore `.prism` where it is exact and `.cutters` elsewhere. The shallow bins that take `.cutters` (release, production tall cut, medians of five, load average 25 to 53, CPU in seconds):

| Configuration | Tall cut | Build CPU | Download CPU |
|---|---|---|---|
| 3.5x2x12, 4 x 4, slit holes, bottom 5 (19.5 mm deep) | `.cutters` | 2.84 | 2.68 |
| 3.5x1.5x12, 4 x 4, slit holes, bottom 5 (14.25 mm) | `.cutters` | 3.49 | 3.52 |
| 3.5x1.5x12, 4 x 4, slit holes, only corners, bottom 5 | `.cutters` | 3.45 | 3.45 |
| 3.5x1.5x12, 4 x 4, full tabs, slit holes, bottom 5 | `.cutters` | 3.55 | 3.55 |
| 3.5x1x12, 4 x 4, slit holes, bottom 5 (9 mm) | `.cutters` | 2.58 | 2.44 |
| 4x2x12, 4 x 4, slit holes, base division 1, bottom 5 | `.cutters` | 2.71 | 2.74 |
| 1x1x12, 4 x 4, auto tabs | `.cutters` | 2.13 | 1.96 |

Single probes beyond the list (medians of five, load average 20 to 22): 3.5x1.5x12 with 4 x 3 Center tabs 3.03 s download, with magnet and screw holes 3.53, with lip style 2 3.45, with a 0.4 mm floor 3.09; 4x1.5x12 with 4 x 4 2.60; 3.5x0.5x12 with 4 x 2 1.82; 3.5x1.5x2 (no tabs, Full) 3.45. The slowest shallow bin, 3.5x1.5x12 with 4 x 4 compartments, takes 3.6 s, under the deep slowest (4.87 s in the same run), because a grid at most 2 cells deep has at most 28 feet against 49. No limit changes.

A second release run of the standard list with the production tall cut gave the same picture: slowest download 4.83 s (full tabs, no holes, bottom 5, half cells) and 4.82 s (slit holes, bottom 5, half cells), slowest build 4.49 s.

Debug, `.prism`, one run (for the record): 0.82 s build CPU for 1x1x2, 4.13 s for the page default, 7.25 s for 4x4x12 with 4 x 4 compartments, 9.18 s and 9.65 s for the slowest half cell rows; downloads 0.82 to 7.60 s. Wall times stay under 0.9 s.

## The standard bin's limits (release, medians of three)

With the standard bin's limits (grid 6, compartments 8, base division 2) every corner with 8 x 8 compartments fails the 5 s rule:

| Configuration | `.prism` build | `.prism` download | `.cutters` build | `.cutters` download |
|---|---|---|---|---|
| 6x6x6, 1 x 1 | 2.36 | 2.58 | 2.49 | 2.67 |
| 6x6x6, 2 x 2, auto tabs | 2.56 | 2.85 | 2.83 | 3.11 |
| 6x6x6, 3 x 3, center tabs | 3.16 | 3.37 | 3.93 | 3.90 |
| 6x6x12, 8 x 8, auto tabs | 5.29 | 5.36 | 6.70 | 6.18 |
| 6x6x12, 8 x 8, no tabs, slit holes, base division 2 | 11.02 | 11.46 | 12.21 | 12.27 |
| 6x6x12, 8 x 8, magnet holes, base division 2, bottom 0.4 | 10.92 | 11.65 | 12.23 | 12.24 |
| 6x6x12, 8 x 8, slit holes, only corners | 5.53 | 5.58 | 6.83 | 6.24 |
| 6x6x2, 8 x 8 (no tabs) | 5.35 | 5.35 | 6.47 | 5.93 |
| 6x6, internal 76.8 mm snapped, no lip (same height), 8 x 8 | 5.39 | 5.38 | 6.54 | 5.92 |
| 5.5x5.5x12, 8 x 8, slit holes (half cells) | 10.50 | 10.87 | 11.90 | 11.88 |

## Cost of wider limits (release, `.prism`, build CPU)

Slit holes are the slowest hole style, so every row has them. Single runs unless marked as medians.

| Limits (grid, compartments, base division) | Slowest configuration | Build CPU |
|---|---|---|
| 6, 8, up to 2 | 6x6x12, 8 x 8, base division 2 | 11.02 (median of three) |
| 6, 6, up to 2 | 6x6x12, 6 x 6, base division 2 | 9.45 (median of three) |
| 6, 4, up to 2 | 6x6x12, 4 x 4, base division 2 | 8.93 (median of three) |
| 6, 4, Auto and 1 | 5.5x5.5x12, 4 x 4 (half cells) | 8.27 (median of three) |
| | 6x6x12, 4 x 4, base division 1 | 6.37 |
| 5, 4, Auto and 1 | 4.5x4.5x12, 4 x 4 (half cells) | 5.87 |
| | 5x5x12, 4 x 4, base division 1 | 4.64 |
| 4, 4, Auto and 1 (the page's limits) | 3.5x3.5x12, 4 x 4, bottom 5 (half cells) | 4.71 (median of five; download 4.89) |

Compartments cost about the same at any grid size: 8 x 8 takes 5.21 s on 3x3 and 5.49 s on 2.5x2.5 (auto division). The feet set the rest: 3.5x3.5x12 with a single compartment and a 5 mm floor takes 3.86 s to download.

## Probes one step beyond each limit (release, `.prism`, medians of three)

Each probe is the slowest in-range configuration (3.5x3.5x12, 4 x 4, slit holes, bottom 5, auto division) with one limit one step further.

| Probe | Build wall | Build CPU | Download wall | Download CPU |
|---|---|---|---|---|
| 5 x 5 compartments | 0.46 | 4.96 | 0.57 | 5.28 |
| Base division 2 (on 4x4x12, 16 cells, 64 feet) | 0.43 | 5.26 | 0.58 | 5.53 |
| Grid 4.5 x 4.5 (81 feet) | 0.56 | 6.51 | 0.77 | 6.91 |
| Height 13 units | 0.41 | 4.62 | 0.54 | 4.78 |
| Height 13 units on 4x4 (bottom 5, 16 feet) | 0.23 | 3.05 | 0.38 | 3.33 |

Every probe except the height breaks the 5 s rule. The height does not set a limit (13 units takes about the same time as 12).

## Limits (provisional)

These limits are provisional. The 5 s of native CPU time stands in for the browser's single-threaded WebAssembly build, and no browser timings exist yet. The browser measurement decides whether they stay, widen or tighten.

- **Grid: 0.5...4 cells per axis.** The feet set this limit. 3.5 x 3.5 is the slowest size in range (two feet per cell along each axis with Auto, 49 feet built twice); a 4.5 x 4.5 grid takes 6.91 s to download and a 5 x 5 grid with base division 1 4.64 s to build.
- **Compartments per axis: 1...4**, at most 4 per grid cell (Q28). 8 x 8 takes over 5 s on every grid from 2.5 x 2.5 up, 6 x 6 5.21 s to build on 3.5 x 3.5, and 5 x 5 5.28 s on the slowest grid. Under center tabs on compartments over 53.2 mm wide, more than one row stays at least 18.7 mm deep, 2 per cell along Y (Q35, "Loose pieces" below); this limit is for the part, not for time.
- **Base division: Auto and 1** (`LiteLimits.baseDivision = .one`; the page's choice is `LiteBaseDivision`). Base division 2 takes 5.53 s on 4x4x12 with 4 x 4 compartments. `validated()` lowers 2, 3 and 4 to 1; the design builds them, as the original does. Half cell grids still split each cell in two with Auto.
- **Height: 2 to 12 units, 6.8 to 76.8 mm internal, 14 to 84 mm overall**, the standard bin's ranges; the height changes the time by under 5 percent.
- **Bottom thickness: 0.4 to 5 mm** (Q32). The thickest floor is the slowest (4.82 to 4.89 s on the slowest grid against 4.39 to 4.43 s at 1 mm).

With these limits every configuration in range builds and downloads in under 5 s of native CPU time on a quiet machine. The slowest, 3.5x3.5x12 with 4 x 4 compartments, slit holes and a 5 mm floor, takes 4.44 to 4.71 s to build (0.40 to 0.46 s wall) and 4.82 to 4.89 s to download (0.53 to 0.61 s wall) over two runs of five, 2 to 4 percent under 5 s. A third run (medians of three, load average up to 71) gave 4.63 s build and 4.84 s download for it, and 4.92 s download with only corners. Under a steady load the same corner passes 5 s (next section).

### The slowest corner per control, through the executable

The release `gridfinity-lite` executable through `CADOVA_CUSTOMIZER_REQUEST` (`/tmp/lite-tools/peak.py`, `/usr/bin/time -l`), three runs each, load average 12 to 16 on 16 cores. The executable adds nothing measurable (1x1x2: 0.82 to 0.86 s against 0.84 s in the benchmark test). Every row is 3.5 x 3.5 x 12 units, 4 x 4 compartments, slit holes, a 5 mm floor and Auto tabs unless it says otherwise.

| Corner | Download CPU | Peak | Triangles |
|---|---|---|---|
| the corner itself | 5.14 to 5.28 s (0.58 s wall) | 679 to 694 MB | 187,860 |
| Only corners | 5.18 to 5.27 | 656 to 674 MB | 192,762 |
| Tab Full / Left / Center / None | 5.14 to 5.30 / 5.14 to 5.20 / 5.01 to 5.27 / 5.05 to 5.16 | up to 698 MB | |
| Lip No lip / No lip (same height) | 5.05 to 5.19 / 4.99 to 5.10 | 613 to 630 MB | 168,236 |
| Internal 76.8 mm snapped, lip 2 / Overall 84 snapped, lip 2 | 5.05 to 5.13 / 5.00 to 5.20 | | |
| Height 2 units | 5.00 to 5.23 | | |
| Magnet and screw | 5.11 to 5.27 | | |
| 2 x 4, Center (partial tabs) | 4.99 to 5.10 | | |
| 2 x 4, Left | 4.85 to 4.89 | | |
| 1 x 4, Center | 4.54 to 4.74 | | |
| Bottom 0.4 | 4.65 to 4.73 | | |
| 4 x 4 grid / 4 x 4 grid with 3 x 4 Center | 3.60 to 3.88 / 3.96 to 4.02 | | |
| 3.5 x 4 grid | 3.57 to 3.62 | | |
| Base division X 1 | 3.51 to 3.54 | | |
| 0.5 x 4, 2 x 4 / 3.5 x 0.5, 1 x 2 Center / page default | 1.47 to 1.52 / 1.69 to 1.82 / 1.77 to 1.85 | 250 MB (default) | 58,854 |

At that load the corner passes 5 s with every tab style, every lip style, both height extremes, the tallest millimeter heights and Only corners. The slowest corner of every control is the same family (grid 3.5 x 3.5, 49 feet; 4 x 4 compartments; slit or screw holes; a 5 mm floor; Auto division; the regular lip), and the tab style, the height and Only corners move it by under 5 percent. Partial tabs do not make a slower corner. No limit is wrong under the provisional rule on a quiet machine, but the margin is 2 to 4 percent there and negative under load; the browser measurement decides.

## Options for tightening

If the browser is slower than the native figures suggest, the rows at or under 4.3 s below meet the 4.3 s target. Release, `.prism`, medians of five, download CPU of the slowest case at each combination (load average 9 to 16 during these runs). Each combination is checked at 2.5x2.5 (half cells, Auto), 3x3 with base division 1 and 3x3 with base division 2 where allowed, all at 12 units with slit holes and a 5 mm floor:

| Grid | Compartments | Base division | Slowest configuration | Download CPU |
|---|---|---|---|---|
| 0.5...3 | 1...4 | Auto, 1 | 2.5x2.5x12, 4 x 4 | 3.23 to 3.28 |
| 0.5...3 | 1...4 | Auto, 1, 2 | 3x3x2, 4 x 4, base division 2 | 4.01 (3x3x12: 3.80 to 3.94) |
| 0.5...3 | 1...6 | Auto, 1 | 2.5x2.5x12, 6 x 6 | 4.17 to 4.27 |
| 0.5...3 | 1...6 | Auto, 1, 2 | 3x3x12, 6 x 6, base division 2 | 4.42 to 4.45 |
| 0.5...3 | 1...8 | Auto, 1 | 2.5x2.5x12, 8 x 8 | 5.41 |
| 0.5...3 | 1...8 | Auto, 1, 2 | 3x3x12, 8 x 8, base division 2 | 6.33 |
| 0.5...4 | 1...3 | Auto, 1 | 3.5x3.5x12, 3 x 3 | 4.61 |
| 0.5...4 (bottom up to 2 mm) | 1...4 | Auto, 1 | 3.5x3.5x12, 4 x 4, bottom 2 | 4.33 |

At grid 3 with base division 2 and compartments 1...4, the other corners take 3.54 to 3.93 s: only corners 3.85, full tabs without holes 3.83, magnet and screw holes 3.92, lip removed (same height) 3.93, 2.5x3 3.67, bottoms 1 and 0.4 3.54.

## Risks

- **Memory kept per download.** Memory grows with every download in one process. Ten downloads of the page default in one test process peak at 1.29 GB against 0.26 GB for one (about 115 MB kept per download), and the whole standard list (16 cases, five builds and five downloads each) at 24.6 GB. The standard bin also grows, by less: ten downloads of its default peak at 486 MB against 153 MB for one (`/usr/bin/time -l` on `swift test`). Neither the lite bin's code nor `GridfinityRebuilt` holds a cache, so the memory is kept below them, in Cadova, Manifold or the allocator. A page that rebuilds on every change in one WebAssembly instance could run out of memory; the browser check should watch the page's memory over repeated builds.
- **The WebAssembly heap.** The slowest corners peak at 656 to 698 MB natively (188k to 193k triangles, a 2.5 MB 3MF with 14 MB of model XML), the default at 235 to 250 MB. With about 115 MB kept per download in one process, a 32-bit WebAssembly heap (4 GB at most) would fill after roughly 30 rebuilds of the slowest bin.
- **Native CPU as a stand-in.** The limits rest on native CPU time; the browser may be slower than that by an unknown factor. Under load the slowest corner already passes 5 s natively (5.0 to 5.3 s at a load average of 12 to 16).

## Memory and mesh size of the full download

Peak resident memory of the release test process (`getrusage`) with one download in it (`GRIDFINITY_LITE_EXTRA_ONLY=1`, one case, one run), and the triangles of its 3MF. The process alone, with the 1x1x2 bin, peaks at 146 MB. The measurement covers the geometry and the 3MF as the benchmark builds them, not the `gridfinity-lite` executable's parameter handling.

| Configuration | Download CPU | Peak memory | Triangles | 3MF (zipped) | Model XML |
|---|---|---|---|---|---|
| 1x1x2, 1 x 1 | 0.84 | 146 MB | 28,610 | 0.42 MB | 2.2 MB |
| 3x3x6, 2 x 2 (page default) | 1.55 | 265 MB | 58,854 | 0.82 MB | 4.5 MB |
| 3.5x3.5x12, 4 x 4, slit holes, bottom 5 (slowest in range) | 5.09 | 717 MB | 187,860 | 2.53 MB | 14.2 MB |
| 3.5x3.5x12, 4 x 4, slit holes, only corners, bottom 5 | 4.98 | 687 MB | 192,762 | 2.58 MB | 14.6 MB |
| 4x4x12, 4 x 4, slit holes, only corners, base division 1, bottom 0.4 (every control at its maximum) | 2.61 | 420 MB | 105,070 | 1.44 MB | 8.1 MB |
| 4x4x12, 4 x 4, slit holes, base division 1, bottom 5 | 3.62 | 651 MB | 175,038 | 2.20 MB | 13.3 MB |
| 6x6x12, 8 x 8, no tabs, slit holes, base division 2 (the standard bin's limits, out of range) | 11.70 | 1838 MB | 520,034 | 6.83 MB | 40.4 MB |

Every configuration in range peaks under 0.75 GB natively, the process included. The standard bin's limits would peak at 1.8 GB.

## Loose pieces (Q35)

Center tabs narrower than their compartment leave loose tabs and divider slivers in shallow compartments, in the original as in the port. A sweep of the page's output (release `gridfinity-lite` through `CADOVA_CUSTOMIZER_REQUEST`, shells of the 3MF counted with vertices merged at 1e-5 mm; `/tmp/lite-fix-tools/pagesweep.py`) before the limit, 6048 configurations: grids 1.5 x (1 column), 3 x (2 columns), 4 x (3 columns) and 4 x (1 column), every one with compartments over 53.2 mm wide; depths 0.5 to 2 cells with every count along Y up to the cap; all six tab styles; heights 2, 3, 4, 6, 9 and 12 units; all three lip styles. 312 had more than one shell, all center tabs (Center, Auto in the middle of three columns, Auto in the last of two columns without the lip), all with more than one row under 18.70 mm deep and at least 3 units high:

The pattern is the same for every center tab (Center on each grid, Auto with three columns, and Auto with two columns under lip styles 1 and 2):

| Depth, count along Y | Compartment depth | Loose |
|---|---|---|
| 0.5 cell, 2 | 8.7 mm | at every height from 3 units |
| 1 cell, 4 | 9.0 | at every height from 3 units |
| 1 cell, 3 | 12.4 | from 4 units; at 3 units only with lip style 2 (3.548 mm taller) |
| 1.5 cells, 4 | 14.25 | from 4 units |
| 2 per cell or fewer | 18.6 and more | never |
| any, at 2 units (no tabs) | | never |

Full, Left, Right and None, and the narrow compartments of a second sweep (672 configurations: 1 x with 4 columns and 2 x with 2, every depth and count, tabs 0, 1, 3 and 5, heights 3, 6 and 12 units, lip styles 0 and 2), never left a loose piece.

The limit is a depth. Behind the front row `fillet_cutter(1)` is `ylen - v_cut_tab` long, and its hull leans past the compartment's front face, from nothing at its bottom to `2 r_f2 + 0.1` minus that length at its top; where the lean passes `d_div` it cuts through the divider, and `fillet_cutter(3)` beside the tab opens the divider too. The lean at the top reaches `d_div` at `ylen = v_cut_tab + 2 r_f2 + 0.1 - d_div` = 18.70 mm (`LiteDesign.centerTabMinimumDepth`). A sweep of 2 rows under a Center tab on unvalidated depths (2 x 0.78 to 1.01 cells, the bin's shell alone, production fillets) found the deepest loose compartment rising with the height toward that limit: 15.75 mm at 4 units, 17.75 at 6, 18.25 at 12, 18.4 at 12 units with the lip removed and the height kept, 18.55 at 30 units. So the limit holds at every height, and in range it falls between 3 per cell (14.25 mm at most) and 2 per cell (18.6 mm at least). `validated()` lowers Compartments Y while more than one row is under it with a center tab.

The cost: 28 of the 6048 configurations are one piece but capped, all at 3 units, the lowest height with tabs (1 cell with 3 compartments and 1.5 cells with 4, under lip styles 0 and 1, and 1.5 cells with 4 under lip style 2).

After the limit, a sweep of 2688 page outputs (the same widths, depths, counts and tab styles at 3, 6 and 12 units with lip styles 0 and 2, and overall heights 14 to 84 mm in steps of 10 with every lip style for Center and for Auto with two columns) found every one a single piece.

## Alternatives considered

- **The standard bin's limits** (grid 6, compartments 8, base division 2): up to 11.65 s CPU to download and 1.8 GB of memory (tables above).
- **`.cutters` as the tall cut for every bin**: 5.21 s to download the slowest case against 4.89 s for `.prism`, so it would break the 5 s rule at these limits.
- **`.prism` for every bin**: faster, but on compartments in 2 or more rows with 2 or more per cell along Y it keeps divider webs in the hollow that the original's tab pieces cut away (up to 15 percent more volume).
- **A height-dependent limit for center tabs**: the depth that stays whole rises with the height, so at 3 units some 3 per cell configurations stay whole. One limit for every height is simpler and costs only those.
- **Full tabs for center tabs on shallow compartments**: keeps the count but changes the tabs; lowering the count keeps the chosen tab.
