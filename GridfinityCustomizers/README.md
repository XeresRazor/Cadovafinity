# GridfinityCustomizers

Customizers for the standard Gridfinity components, written in Swift with
[Cadova](https://github.com/tomasf/Cadova). Each component is meant to be its own web customizer
page. The baseplate, the standard bin, the spiral vase bin and the lite bin are done.

- `GridfinityModels`, the library: the baseplate model (`BaseplateConfiguration`,
  `BaseplateDesign`), the customizer's input with its defaults (`BaseplateInput`) and its ranges
  (`BaseplateLimits`); the standard bin's (`BinConfiguration`, `BinDesign`, `BinInput`,
  `BinLimits`); and the spiral vase model (`VaseConfiguration`, `VaseGeometry`, `VaseDesign`), its
  input (`VaseInput`) and its ranges (`VaseLimits`); and the lite bin's (`LiteConfiguration`,
  `LiteDesign`, `LiteInput`, `LiteLimits`).
- `gridfinity-baseplate`, the executable: the baseplate customizer page's project.
- `gridfinity-bin`, the executable: the standard bin customizer page's project.
- `gridfinity-vase`, the executable: the spiral vase customizer page's project.
- `gridfinity-lite`, the executable: the lite bin customizer page's project.

## The baseplate page

A port of `gridfinity-rebuilt-baseplate.scad`. The page has one model, "Baseplate", made of one
part named "Baseplate". The download is placed with its lowest point at z = 0, on the bed. The
page's description reports the resulting plate, for example "Plate: 5 x 5 cells, 209.5 x 209.5 mm"
for the defaults.

The controls, in the order the page lists them. Every default comes from `BaseplateInput.defaults`
and every range from `BaseplateLimits`.

| Control | Shown | Range | Default | OpenSCAD |
|---|---|---|---|---|
| Plate style | always | Thin, Weighted, Skeletonized, Screw together, Screw together minimal | Thin | `style_plate` |
| Size by | always | Grid cells, Drawer size | Grid cells | |
| Grid width | Grid cells | 1 to 10 cells | 5 | `gridx` |
| Grid depth | Grid cells | 1 to 10 cells | 5 | `gridy` |
| Drawer width | Drawer size | 42 to 420 mm | 210 | `distancex` |
| Drawer depth | Drawer size | 42 to 420 mm | 210 | `distancey` |
| Align width | Drawer size | -1 to 1, step 0.1 | 0 | `fitx` |
| Align depth | Drawer size | -1 to 1, step 0.1 | 0 | `fity` |
| Magnet holes | styles with a floor | on, off | on | `enable_magnet` |
| Screw holes | styles with a floor | None, Countersink, Counterbore | Counterbore | `style_hole` |
| Screw diameter | screw together styles | 1.5 to 6 mm | 3.35 | `d_screw` |
| Screw head diameter | screw together styles | 3 to 12 mm | 5 | `d_screw_head` |
| Screw spacing | screw together styles | 0 to 3 mm | 0.5 | `screw_spacing` |
| Screws per cell | screw together styles | 1 to 3 | 1 | `n_screws` |
| Color | always | any color | #C8CDD6 (light grey) | |

The styles with a floor are Weighted, Skeletonized, Screw together and Screw together minimal. In
Drawer size mode the plate holds as many whole 42 mm cells as fit in the drawer and is padded to
the drawer size; the two Align controls decide where the padding goes. The page does not limit
the plate to a printer bed: a plate larger than the bed is meant to be printed in parts.

## The bin page

A port of `gridfinity-rebuilt-bins.scad`. The page has one model, "Bin", made of one part named
"Bin". The bin stands on its feet at z = 0, centered on the origin in X and Y. The page's
description reports the resulting bin, for example "Bin: 3 x 2 cells, 125.5 x 83.5 x 45.55 mm" for
the defaults. The mesh is 0.005 mm wider than `gx * 42 - 0.5`, as the OpenSCAD output is, and its
highest vertex is 0.0004 mm below `topHeight` because the lip's top edge is rounded.

The controls, in the order the page lists them. Every default comes from `BinInput.defaults` and
every range from `BinLimits`. A control is listed only when the build reads it.

| Control | Shown | Range | Default | OpenSCAD |
|---|---|---|---|---|
| Grid width | always | 0.5 to 6 cells, step 0.5 | 3 | `gridx` |
| Grid depth | always | 0.5 to 6 cells, step 0.5 | 2 | `gridy` |
| Height style | always | 7 mm units, Internal height, Overall height | 7 mm units | `gridz_define` |
| Snap to 7 mm | Internal height, Overall height | on, off | off | `enable_zsnap` |
| Lip style | always | Regular lip, No lip, No lip (same height) | Regular lip | `style_lip` |
| Interior | always | Compartments, Cylinders, Solid | Compartments | `divx`, `divy`, `cdivx`, `cdivy` |
| Compartments X | Compartments | 1 to 8, at most 4 per grid cell | 1 | `divx` |
| Compartments Y | Compartments | 1 to 8, at most 4 per grid cell (2 with a scoop under a tab across the compartment) | 1 | `divy` |
| Tab style | Compartments, bin 21 mm or taller | Full, Auto, Left, Center, Right, None | Auto | `style_tab` |
| Scoop | Compartments | 0 to 1, step 0.1 | 1 | `scoop` |
| Cylinders X | Cylinders | 1 to 10 (at most 100 overlapping pairs along X) | 3 | `cdivx` |
| Cylinders Y | Cylinders | 1 to 10 (at most 100 overlapping pairs along Y) | 2 | `cdivy` |
| Cylinder diameter | Cylinders | 1 to 40 mm | 10 | `cd` |
| Cylinder height | Cylinders | 0.5 to 80 mm | 1 | `ch` |
| Recess depth | Cylinders | 0 to 80 mm | 1 | `c_depth` |
| Cylinder orientation | Cylinders | Along X, Along Y, Vertical | Vertical | `c_orientation` |
| Internal block height | Solid | 0 to 80 mm (under the storage height) | 0 (default height) | `height_internal` |
| Holes | always | None, Magnet, Magnet and screw, Magnet and screw (printable slit), Refined (no glue) | Refined (no glue) | `style_hole` |
| Only corners | Magnet, Magnet and screw, Magnet and screw (printable slit) | on, off | off | `only_corners` |
| Base division X | always | Auto, 1, 2 | Auto | `div_base_x` |
| Base division Y | always | Auto, 1, 2 | Auto | `div_base_y` |
| Color | always | any color | #FF6347 (tomato) | |

Exactly one height control is listed, by Height style: Height (2 to 12 units, step 1, default 6,
`gridz`), Internal height (6.8 to 76.8 mm, step 1, default 34.8) or Overall height (14 to 84 mm,
step 1, default 42). 34.8 mm inside and 42 mm overall are the same bin as 6 units. The lip stands
above the Overall height by 3.55 mm.

The storage height (`$dh`, from the top of the feet to the top of the wall) depends on the lip
style:

| Lip style | Storage height | With Snap to 7 mm |
|---|---|---|
| Regular lip | 9 to 79 mm in every height style | 9 to 79 mm |
| No lip | 9 to 79 mm; with Overall height 9 to 75.45 mm, since the original takes the lip out of the overall height (Q2) and the minimum rises by the lip | 9 to 79 mm |
| No lip (same height) | 12.55 to 82.55 mm in every height style: the original adds the lip's 3.548 mm (Q2) | 16 to 86 mm |

### Limits

The ranges come from the build-time benchmark in
`docs/superpowers/notes/2026-11-21-bin-build-times.md`. The rule: every configuration in range
builds natively in under 5 s of CPU time in a release build, since the page builds on one thread in
WebAssembly. The slowest bin in range (6x6x12, 8 x 8 compartments, no tabs, base division 2, slit
holes) takes 4.29 s of CPU time to build (0.50 s wall time) and 4.10 s for the download with its
3MF. Nine compartments per axis take 4.68 s and ten 5.16 s, so the maximum is 8.

Cylinders are limited by count and by overlap. Cylinders along X or Y that are longer than their
spacing overlap their neighbors on the same axis, and each overlapping pair adds a boolean:
`validated()` lowers the count along the axis until at most 100 pairs overlap
(`BinLimits.maxOverlappingCylinderPairs`, `BinDesign.overlappingCylinderPairs`). The slowest
cylinder bins in range take 3.90 s of CPU time for the download (6x6x12, 10 x 10 vertical
cylinders, base division 2, slit holes); 11 x 11 vertical cylinders take 4.16 to 4.38 s, 12 x 12
4.51 to 4.56 s, and 8 x 8 along Y, 160 mm long (200 pairs), 4.94 to 5.12 s.

Peak memory and the browser were not part of the benchmark. Measured once with the release
`gridfinity-bin`, the slowest compartment bins peak at 873 MB (no tabs) and 912 MB (auto tabs) of
resident memory natively, with a 3MF of 328k triangles (26.3 MB uncompressed, 3.9 MB zipped),
against 117 MB and 41k triangles for the default bin. Nothing was timed or measured in a browser.

The page offers Base division Auto, 1 and 2 only. `BaseDivision` in the code has the original's
five values (Auto, 1, 2, 3, 4), so a configuration that reproduces the original builds, but 3 and 4
build too slowly for the page: every foot is a separate solid, 4 is 576 feet on a 6x6 bin (4.4 s of
CPU time solid, 10.1 s with 12 x 12 compartments), and 3 takes 5.9 s with 8 x 8 compartments
and 5.2 s with 6 x 6. `validated()` lowers 3 and 4 to 2.

### Differences from the original

- The Interior choice. In the original a bin is solid unless `divx` and `divy` (or `cdivx` and
  `cdivy`) are both above 0. The page asks for the interior explicitly, and compartment and
  cylinder counts are at least 1 per axis.
- The lip styles remove the lip. In the original, `gridfinity-rebuilt-bins.scad` does not pass
  `style_lip` to `gridfinityInit`, so lip styles 1 and 2 change only the height and the wall keeps
  its stacking lip. The port passes the lip style to the wall and the cutters. The configuration
  `BinConfiguration.openSCADOriginal` turns this off and reproduces the file exactly.
- Internal block height is offered only for the Solid interior. With compartments the original
  moves the cutters down by the difference, which cuts the whole reduced block (Q3). With
  cylinders the original lowers the block to the internal height and `cut_move` places the recess
  and the cylinders at its top (`$dh0 + h_base`). A Recess depth larger by the difference puts the
  cylinders at the same height and cuts the block down to the same recess floor; it differs only
  by the thin part of the block between the recess and the wall above that floor (1653 mm^3 of
  84329 mm^3 on a 2x2x6 bin with internal height 12). The page keeps the Recess depth as the one
  control for the cylinders' height.
- Only corners is offered only for hole styles 1 to 3 (Magnet, Magnet and screw, Magnet and screw
  with the printable slit). With style 0 the original cuts four plain magnet holes (Q22),
  and with style 4 four magnet and screw holes instead of refined holes (Q6).
- Sub-divided feet (half cells, or a base division above 1) get holes only with Only corners, since
  each hole sits at a fixed distance from a sub-foot's center, which falls outside the smaller foot.
- The Overall height does not include the lip: a regular lip stands 3.55 mm above it, as in the
  original.
- At most 4 compartments per grid cell (a 10.5 mm pitch, 9.0 mm compartments), since in narrower
  compartments the original replaces a cutter piece by a bare sphere that notches the floor (Q28).
- At most 2 compartments per grid cell along Y when the label tab spans the compartment's width
  (Full, or any tab on compartments up to 53.2 mm wide) and the scoop is above 0. The tab covers
  the top of the compartment from its back to about 16 mm, and the original closes compartments
  shallower than about 16.6 mm under it (3 or more per cell); at 2 per cell (19.2 mm and deeper) a
  slot stays open in front of the tab. A bin half a cell deep with the regular lip has one 18.6 mm
  compartment, which such a tab also closes, so validation removes the tab there (Q30).
- Cylinders along X or Y are limited to 100 overlapping pairs along their axis, for the build time
  (see Limits). The original has no limit.
- The page builds at Cadova's default segmentation (2 degrees, 0.15 mm), finer than the file's
  `$fa = 8`, `$fs = 0.25`: the scoop circle has 180 segments where the file has 45, for example.
  Only the fillet sphere keeps OpenSCAD's 45 segments (`BinDesign.productionFillets`). The default
  bin is 101433.36 mm^3, 0.11 percent less than the file's 101549.88 mm^3
  (`gridfinity-rebuilt-bins.scad -D divx=1 -D divy=1` at its own settings).
- Bins under 21 mm tall have no tabs in the original, so Tab style is not listed for them.
- The custom `cut()` layouts of the file's examples need source editing and are not offered.

### Alternatives considered

- A 3D round offset (`FilletConstruction.offset`) for the compartment fillets: far outside the
  reference tolerances (about 11 to 12 mm^3 per case) and 37 to 40 s of CPU time on the largest bin.
  The page uses the exact Minkowski sum with 45 sphere segments. See `../GridfinityRebuilt/README.md`.
- Base division 3 and 4 on the page, and more than 8 compartments per axis: they miss the 5 s rule
  (see Limits).
- Up to 12 cylinders per axis without an overlap limit: 12 x 12 cylinders 160 mm long along X take
  9.07 to 9.29 s of CPU time for the download, and 12 x 12 vertical cylinders 4.51 to 4.56 s, above
  the 4.3 s that keeps the margin of the compartment limit.
- A tab removed whenever compartments are shallow, instead of the Y limit: it keeps more
  compartments but drops a tab style the user chose; the limit keeps the tabs, as the label is the
  reason to choose a tab style.
## The lite bin page

A port of `gridfinity-rebuilt-lite.scad`. The lite bin is the standard bin with hollow feet: the
feet are shells 0.95 mm thick above a floor, so the compartments reach down into them, with a
boss around each hole. It uses less plastic and prints faster than the
standard bin, and has no scoop. The page has one model, "Lite bin", made of one part named "Lite
bin". The bin stands on its feet at z = 0, centered on the origin in X and Y. The page's
description reports the resulting bin, for example "Bin: 3 x 3 cells, 125.5 x 125.5 x 45.55 mm"
for the defaults, and the download is `Lite bin.3mf`. The mesh is 0.005 mm wider than
`gx * 42 - 0.5`, as the OpenSCAD output is, and its highest vertex is 0.0004 mm below `topHeight`
because the lip's top edge is rounded.

The controls, in the order the page lists them. Every default comes from `LiteInput.defaults`
and every range from `LiteLimits`. A control is listed only when the build reads it.

| Control | Shown | Range | Default | OpenSCAD |
|---|---|---|---|---|
| Grid width | always | 0.5 to 4 cells, step 0.5 | 3 | `gridx` |
| Grid depth | always | 0.5 to 4 cells, step 0.5 | 3 | `gridy` |
| Height style | always | 7 mm units, Internal height, Overall height | 7 mm units | `gridz_define` |
| Lip style | always | Regular lip, No lip, No lip (same height) | Regular lip | `style_lip` |
| Snap to 7 mm | Internal height, Overall height; 7 mm units with No lip (same height) | on, off | off | `enable_zsnap` |
| Compartments X | always | 1 to 4, at most 4 per grid cell | 2 | `divx` |
| Compartments Y | always | 1 to 4, at most 4 per grid cell; at most 2 per cell under center tabs on compartments over 53.2 mm wide | 2 | `divy` |
| Tab style | bin 21 mm or taller, or 2 or more rows of compartments, 2 or more per cell along Y | Full, Auto, Left, Center, Right, None | Auto | `style_tab` |
| Holes | always | None, Magnet, Magnet and screw, Magnet and screw (printable slit) | None | `style_hole` |
| Only corners | Magnet, Magnet and screw, Magnet and screw (printable slit), on any grid but 1 x 1 | on, off | off | `only_corners` |
| Base division X | a width that ends in a half cell | Auto, 1 | Auto | `div_base_x` |
| Base division Y | a depth that ends in a half cell | Auto, 1 | Auto | `div_base_y` |
| Bottom thickness | always | 0.4 to 5 mm, step 0.1 | 1 | `bottom_layer` |
| Color | always | any color | #FF6347 (tomato) | |

Exactly one height control is listed, by Height style: Height (2 to 12 units, step 1, default 6,
`gridz`), Internal height (6.8 to 76.8 mm, step 1, default 34.8) or Overall height (14 to 84 mm,
step 1, default 42; 17.548 mm and up without the lip). 34.8 mm inside and 42 mm overall are the
same bin as 6 units. The lip stands above the Overall height by 3.55 mm. The storage heights
are those of the standard bin's page (see "The bin page").

Snap to 7 mm rounds the height up to a multiple of 7 mm. In 7 mm units the height is already one,
except with No lip (same height), which adds the lip's 3.548 mm, so Snap is listed there and
nowhere else in units (`LiteDesign.snapChangesHeight`). It follows Lip style on the page.

Auto base division puts one foot per cell on a whole number of cells, as 1 does, so each Base
division control is listed only along a grid size that ends in a half cell, where Auto splits each
cell in two (`LiteDesign.baseDivisionXChangesPart`). Only corners moves the holes to the bin's four
outer corners. On a 1 x 1 bin those are the foot's own holes, so it is not listed there
(`LiteDesign.onlyCornersChangesPart`).

The Holes control puts holes under the feet, each inside a boss: the hollow leaves 0.95 mm, the
foot's wall, beside each hole and 1.9 mm over a magnet hole, but over a screw hole (Magnet and
screw, with or without the slit) only the 0.25 mm between the foot's top at z = 5 and the hollow's
slab at 5.25, as in the original. Feet smaller than a grid cell (Auto base division on a grid size
that ends in a half cell) get holes only with Only corners: each hole sits 13 mm from its foot's
center, outside a half-cell foot, so on such a grid Holes changes nothing until Only corners is on
or the base division is 1 (Q4; `lite_1_5x1x3_holes*`).

Bottom thickness is the floor under the hollow. Every value up to 0.3935 mm (the shrunken foot's
own bottom) gives the same part and 0.4 a different one, so the range starts at 0.4; above 5.25 mm
the hollow's refill changes the part, so it stops at 5 and every value in range is meaningful.

### How the hollow is built

The original subtracts the whole tall bin (`height(20, 0)`, 135 mm, with the compartments) from
the shrunken feet. Inside the interior footprint and in the height range of the feet, that bin is
solid except for its cutters, so the port builds each cutter set once and intersects the feet with
the tall bin's cutters instead of subtracting the tall bin (Q33). The part below the hollow,
between z = 5 and 7.4, is built as in the original (Q34). The literal subtraction exists only in a
test.

The production tall cut depends on the compartments (`LiteDesign.productionTallCut`). Each tall
cutter is a main piece and, under tabs, a piece behind the tab whose profile is the compartment's
depth less the tab's cut. When that piece is shorter than `2 r_f2 + 0.1`, its rounded hull leans
past the compartment's front face, into the divider, inside the feet's height range. Where no
piece leans that far (`LiteDesign.tallCuttersAreMainPieces`: compartments at least 19.9 mm deep
with more than one row, 12.13 mm with one, any depth without tabs), the tall cutters are their
main piece's straight section there, and the page builds `LiteTallCut.prism`, an extrusion of the
compartment rectangle plus the shadow of OpenSCAD's sphere. It is the same solid and builds faster
(4.89 s against 5.21 s of CPU time for the slowest download). In range the shallower compartments
are those in 2 or more rows with 2 or more per cell along Y (19.5 mm deep and less); they take
`LiteTallCut.cutters`, the full tall cutters, so the hollow is the original's there too
(`lite_1x1x12_div4x4`, `lite_4x1x6_div1x4_tab3`, `lite_1x1x6_div4x4_full`, `lite_1x1x6_div1x2`
and `lite_1_5x0_5x2_div1x2_tab{0,5}`; `.prism` gives 0.1 to 15 percent more volume on such bins). Because the tab pieces shape the hollow, the
tab style changes such a bin even under 21 mm, where it has no tabs, so Tab style is listed for it
(`LiteDesign.tabStyleChangesPart`). The slowest of these bins (3.5 x 1.5 x 12 units, 4 x 4
compartments, slit holes, 5 mm floor) takes 3.6 s to download.

### Limits

The limits are provisional. The rule they come from, every configuration in range building and
downloading in under 5 s of native CPU time in a release build, is a stand-in for the browser's
single-threaded WebAssembly build, and no browser timings exist yet. The browser measurement
decides whether they stay, widen or tighten. The numbers, the options for tightening and a
memory-growth risk are in `docs/superpowers/notes/2026-11-21-lite-build-times.md`.

- Grid: 0.5 to 4 cells per axis. The feet set the cost: each is built twice (the base and the
  shrunken core), and a half cell grid has two feet per cell along that axis with Auto. The
  slowest size in range is 3.5 x 3.5 (49 feet); 4.5 x 4.5 takes 6.9 s to download.
- Compartments: 1 to 4 per axis, at most 4 per grid cell. 8 x 8 takes over 5 s on every grid from
  2.5 x 2.5 up, and 5 x 5 takes 5.3 s on the slowest grid. Under center tabs on compartments over
  53.2 mm wide, more than one row of compartments is kept at least 18.7 mm deep (2 per cell along
  Y), so the bin is one piece (see the differences below).
- Base division: Auto and 1. Base division 2 quadruples the feet and takes 5.5 s on 4 x 4.
  `LiteLimits.baseDivision` is `.one`, and `validated()` lowers larger values to it; the design
  builds them, as the original does.
- Heights: the standard bin's ranges. The height changes the time by under 5 percent.
- Bottom thickness: 0.4 to 5 mm. The thickest floor is the slowest, about 10 percent over 1 mm.

The slowest bin in range (3.5 x 3.5 x 12 units, 4 x 4 compartments, slit holes, 5 mm floor) takes
4.4 to 4.7 s of CPU time to build and 4.8 to 4.9 s for the download with its 3MF (0.4 to 0.6 s of
wall time) on a quiet machine, 2 to 4 percent under the rule; under a load average of 12 to 16 the
same bin and its neighbors (every tab and lip style, both height extremes, Only corners) take 5.0
to 5.3 s. Native memory peaks at 717 MB for it (188k triangles, a 2.5 MB 3MF), against 265 MB and
59k triangles for the default bin. Memory also grows by about 115 MB with each download in one
process: a 32-bit WebAssembly heap (4 GB at most) would fill after about 30 downloads of the
slowest bin, which a page that rebuilds on every change could reach.

### Differences from the original

- The lip styles remove the lip. In the original, `gridfinity-rebuilt-lite.scad` does not pass
  `style_lip` to `gridfinityInit`, so lip styles 1 and 2 change only the height and the wall keeps
  its stacking lip (Q31). The port passes the lip style to the wall and the cutters. The
  configuration `LiteConfiguration.openSCADOriginal` turns this off and reproduces the file
  exactly.
- The bottom thickness is 0.4 to 5 mm (Q32). In the original every value up to 0.3935 mm gives the
  same floor, and above 5.25 mm part B refills the hollow.
- Refined holes (style 4) are not offered: the original's refined hole ignores the core's offset,
  so no boss is left around it, and the file omits it from its choices (Q9).
- At least one compartment per axis (Q8). A count of 0 in the original gives the plain solid bin,
  which is the standard bin with the Solid interior.
- Only corners is offered only for hole styles 1 to 3 (Q22): with None the original cuts four
  plain magnet holes.
- At most 4 compartments per grid cell, since in narrower compartments the original replaces a
  cutter piece by a bare sphere that notches the floor (Q28). The lite bin has no scoop, so a tab
  across the compartment closes no pocket (Q35).
- Center tabs on compartments over 53.2 mm wide keep more than one row of compartments at least
  18.7 mm deep, which allows 2 per grid cell along Y (Q35). In shallower rows the original's
  cutter behind the tab leans through the divider in front of it and the cutter beside the tab
  opens the divider too, so the tab and the divider under it come loose: 3 x 1 x 6 with 2 x 3
  compartments has two loose tabs and two divider slivers, 1.5 x 1.5 x 12 with 1 x 4 three loose
  tabs. Auto tabs are center tabs except in the first column and, with the lip, the last, so the
  same limit applies to Auto with three columns, or two without the lip. The limit,
  `LiteDesign.centerTabMinimumDepth` (`v_cut_tab + 2 r_f2 + 0.1 - d_div`), is the depth where
  that lean stops reaching through the 1.2 mm divider; `validated()` lowers Compartments Y until
  it holds. Left, Right and Full tabs and narrower compartments leave every count whole.
- Sub-divided feet (half cells with Auto) get holes only with Only corners, since each hole sits
  at a fixed distance from a sub-foot's center, which falls outside the smaller foot (Q4).
- The Overall height does not include the lip: a regular lip stands 3.55 mm above it, as in the
  original (Q25).
- Bins under 21 mm tall have no tabs in the original (Q26), so Tab style is listed for them only
  where the tall bin's tab pieces shape the hollow (see "How the hollow is built").
- The page builds at Cadova's default segmentation (2 degrees, 0.15 mm), finer than the file's
  `$fa = 8`, `$fs = 0.25`. Only the fillet sphere keeps OpenSCAD's 45 segments
  (`LiteDesign.productionFillets`).
- Base division 2 to 4 are not offered (see Limits).

### Alternatives considered

- Subtracting the tall bin as the original does: the same part, with the tall bin built as a full
  bin a second time.
- `LiteTallCut.cutters`, the full tall cutters, as the production tall cut for every bin: the same
  part, and 5.21 s of CPU time to download the slowest case against 4.89 s for `.prism`.
- `LiteTallCut.prism` for every bin: faster, but on compartments under 19.9 mm deep it leaves the
  divider webs in the hollow that the original's tab pieces cut away, so the page would not build
  the original's part there.
- A height-dependent limit for center tabs: at 3 units some 3 per cell configurations stay whole,
  and the depth that stays whole rises with the height toward 18.7 mm. One limit for every height
  is simpler to state and costs only those few configurations.
- Turning center tabs into full tabs on shallow compartments instead of lowering the count: it
  keeps the count but changes the part's tabs, while the limit keeps the chosen tab.
- The standard bin's limits (grid 6, compartments 8, base division 2): up to 11.65 s of CPU time
  to download and 1.8 GB of memory.
- Limits that keep the slowest case at or under 4.3 s, the standard bin's margin: for example grid
  0.5 to 3 with 1 to 4 compartments, or grid 0.5 to 4 with 1 to 3 compartments (4.61 s, still
  over). They are listed in the build-times note and wait for the browser timings.

## The spiral vase page

A port of `gridfinity-spiral-vase.scad`, for a slicer's spiral vase mode. The page has two models,
each with one part:

- "Vase bin", with the part "Vase bin": the bin. It stands with its lowest point at z = 0, centered
  on the origin in X and Y. The default bin is 41.499 mm wide in X and Y (x and y from -20.7495 to
  20.7495) and its highest point is 40.5476 mm above the bed (the lip's rounded top). A bin with
  0 bottom layers has no floor and is lowered by one layer (plus 0.01 mm) so that it stands on the bed.
- "Vase base", with the part "Vase base": a one-cell base that presses into the X-shaped slots in
  the bin's floor. It stands upright with its foot on the bed (z = 0 to 6.05 mm with the defaults:
  the 5 mm base height plus the bottom layers). Print one base per slotted cell, separately.

Both parts are placed on the bed with their lowest point at z = 0. The bin is one solid. Hairline cuts of 0.001 mm in
the model (the "magic slices") make the slicer's single outline trace double walls, dividers and
tabs, so the preview cannot show them. The page keeps them in the 3MF.

Slicer settings, for both parts:

- Spiral vase mode (also called vase mode or spiralize outer contour) on.
- Line width equal to the page's **Line width**.
- Layer height equal to the page's **Layer height**.
- Bottom layers (solid bottom layers) equal to the page's **Bottom layers**.
- No top layers.

The page's description reports these three values for the current settings. Walls, dividers and
tabs are two lines wide, and the dividers are built one block per layer, so the model and the
slicer must agree on the line width and the layer height.

The controls, in the order the bin tab lists them. Every default comes from `VaseInput.defaults`
and every range from `VaseLimits`. A control is listed only when the build reads it. The first
three are listed on both tabs; the bin tab can list every control but Magnet holes, and the base tab lists only
Line width, Layer height, Bottom layers, Magnet holes, Base attachment and Color.

| Control | Shown | Range | Default | OpenSCAD |
|---|---|---|---|---|
| Line width | both tabs | 0.25 to 1 mm, step 0.05 | 0.6 | `nozzle` |
| Layer height | both tabs | 0.1 to 0.6 mm, step 0.05, at most the line width | 0.35 | `layer` |
| Bottom layers | both tabs | 0 to 10, at most a 5 mm floor | 3 | `bottom_layer` |
| Grid width | bin | 1 to 6 cells | 1 | `gridx` |
| Grid depth | bin | 1 to 6 cells | 1 | `gridy` |
| Height style | bin | 7 mm units, Internal height, Overall height | 7 mm units | `gridz_define` |
| Compartments | bin | 1 to 12, at most 3 per grid cell, at most 3000 divider slabs | 2 | `n_divx` |
| Stacking lip | bin | on, off | on | `enable_lip` |
| Pinch | Stacking lip on | on, off | on | `enable_pinch` |
| Tab style | bins that can have tabs | Continuous, Broken, Auto, Right, Center, Left, None | Continuous | `style_tab` |
| Funnels | bins whose tabs can have funnels | on, off | on | `enable_funnel` |
| Scoop | bin | on, off | on | `enable_scoop_chamfer` |
| Front inset | Scoop on | on, off | on | `enable_inset` |
| Base attachment | both tabs | All cells, Corners, Edges, Auto, None | All cells | `style_base` |
| Magnet holes | base | on, off | on | `enable_holes` |
| Color | both tabs | any color | #FF6347 (tomato) | |

Exactly one height control is listed after Height style, by its value: Height (2 to 12 units,
step 1, default 6, `gridz`), Internal height (6.8 to 76.8 mm, step 1, default 34.8) or Overall
height (17.8 to 87.8 mm, step 1, default 45.8). Internal height and Overall height also list Snap
to 7 mm (on, off, default off, `enable_zsnap`). Internal height, and Overall height with the
stacking lip, describe the same bins as 2 to 12 units (storage heights of 9 to 79 mm), and 34.8 mm
inside and 45.8 mm overall are the same bin as 6 units. In Overall height with the lip, the lip
(3.8 mm) is part of the height. Without the lip the original subtracts nothing, so Overall height
gives storage heights of 12.8 to 82.8 mm, and up to 86 mm with Snap to 7 mm (87.8 mm rounds up to
91 mm).

Tab style is listed only for bins that can have tabs: more than 3 units, and tabs that stay above
the bed (see the differences below). An Overall height bin's height depends on the lip, so
Stacking lip and Pinch come before the tabs. Funnels is listed only when the bin's tabs can have
funnels: tabs (a tab style other than None) and compartments wider than 31.2 mm plus four line
widths, 33.6 mm at the default line width (so no 1-cell bin with 2 or 3 compartments has them). Both conditions come from
the model (`VaseGeometry.tabsPossible` and `funnelsPossible`), so the page lists them exactly
when they change the bin.

Bottom layers is also limited by the floor it makes, `layer * bottom_layer`: at most 5 mm (the
base height), so layer height 0.6 mm allows 8 bottom layers and 0.55 mm allows 9. The page lowers
the bottom layers to fit, and its description reports what the parts get.

### Limits

The ranges keep every bin in them buildable in a browser. The build time of a bin with dividers
follows the number of divider slabs: one layer-tall block per layer and divider, which is the
number of layers times the dividers. The page allows at most 3000 slabs, and lowers the number of
compartments to stay under that. Tall bins with thin layers therefore allow fewer compartments: a
6 x 6 bin, 12 units tall, at layer height 0.1 mm allows 4 compartments, not 12.

The benchmark (`docs/superpowers/notes/2026-11-21-vase-build-times.md`, release build on an M4
Max) times the whole download, the build and the 3MF export, and keeps every bin in range under
5 s of CPU time. The slowest, a 6 x 6 bin with an internal height of 72.8 mm at layer 0.1 mm with
5 compartments and broken tabs (2984 slabs), takes 4.1 s of CPU time end to end (0.6 s wall
time), with a peak memory of about 340 MB, 120,000 triangles and a 1.2 MB 3MF. The other bins at
the cap take 3.3 to 4.1 s; the default bin takes 1.1 s and the base 0.45 s. The cap leaves about
18 percent under the 5 s rule. The largest download is about 136,000 triangles and 1.3 MB (line
width 1.0), and the most memory any download needs is about 360 MB.

The thinnest margins of the ranges build cleanly. At line width 1.0 the pinch's corner cut keeps 0.346
mm of wall, and a 1 x 1 bin with three broken tabs has a tab cutter 1.0 mm long. Its geometry matches OpenSCAD
(`vase_1x1_div3_broken_nozzle10`). With four compartments in a cell a broken tab's cutter would
have no length left, hence the limit of 3 per cell.

### Differences from the original

- Tabs are dropped when they would reach below the bed. In the original, a low bin in a millimeter
  height style (an internal height of 12 mm, for example) gets a tab wedge that reaches below z = 0
  and opens the floor. The port keeps the original's rule that bins of 3 units or less have no tabs
  and adds this one. Among the whole-file reference cases, only that one differs from the original. The
  reference harness reproduces the rule in a patched copy of the original (`--check-vase-patch`).
- The page lists Pinch only with the stacking lip. In the original, the pinch also runs without the lip and nicks
  the outer top edge of the lipless wall; the page passes `pinch = false` without the lip. The
  model itself matches the original in both cases.
- The page keeps the floor (`layer * bottom_layer`) at most 5 mm thick. In the original, a thicker
  floor (10 layers of 0.6 mm, for example) leaves the top of the base's shell and ribs above its
  last cut, which reaches only the base height: a ring floating over the cross, which cannot print.
  The model reproduces the original; the page lowers the bottom layers instead.
- The tab angle (`a_tab`) is fixed at 40 degrees and is not offered.
- `type` (bin or base) is replaced by the two models, "Vase bin" and "Vase base".
- The height styles' lip allowance (3.8 mm) is not offered as a control.

### Alternatives considered

- A cap on the compartments alone (12 per bin at every layer height) takes 7.7 to 8.3 s of CPU time
  for the 6 x 6 x 12 bin at layer 0.1 mm. A cap on the slab count follows the cost, and keeps a
  limit of 12 compartments where the layers are thicker.
- A cap of 3200 or 3500 slabs keeps the 6 x 6 x 12 bin at layer 0.1 mm with 5 compartments (3144
  slabs), whose download takes 4.1 to 4.4 s (median 4.3 s): at or past the 14 percent margin the
  standard bin keeps. A cap of 3100 lets an internal height of 74.8 mm at layer 0.1 mm keep 5
  compartments (3064 slabs, 4.2 s), too close to it. A cap of 4000 slabs passes natively, but
  leaves only 3 to 6 percent (4.70 to 4.83 s for the slowest bin's build alone), too little for
  the slower browser build. A cap of 4500 does not pass.
- The floor limit could instead extend the base's last cut up to the floor's top. The page keeps
  the original's geometry and limits the input.
- Raising the layer minimum or lowering the maximum height or grid: neither sets the time without
  dividers (6 x 6 x 12 with one compartment at layer 0.1 mm takes 1.1 s), so they would remove bins
  that build quickly.

## License and credits

MIT, see `LICENSE`. Original Gridfinity system by Zachary Freedman and Voidstar Lab LLC. The
baseplate, the standard bin, the spiral vase bin and the lite bin are ports of
[gridfinity-rebuilt-openscad](https://github.com/kennetek/gridfinity-rebuilt-openscad) by Kenneth
Hodson (MIT). This is a port to Swift and Cadova by David Green. `LICENSE` reproduces
the licenses of gridfinity-rebuilt-openscad and of Gridfinity.

## Dependencies

- [Cadova](https://github.com/tomasf/Cadova) 1.3.0 or later.
- `../GridfinityRebuilt`, the shared library (a path dependency). Its `GridfinityTestSupport`
  product is used by the tests.

## Build and test

```
swift build
swift test
swift run gridfinity-baseplate
swift run gridfinity-bin
swift run gridfinity-vase
swift run gridfinity-lite
```

`swift run gridfinity-baseplate` writes `Models/Baseplate.3mf` for the default plate (5 x 5 cells,
thin, 209.5 x 209.5 x 4.4 mm). `swift run gridfinity-bin` writes `Models/Bin.3mf` for the default
bin (3 x 2 cells, one compartment, 125.505 x 83.505 x 45.5476 mm). `swift run gridfinity-vase`
writes `Models/Vase bin.3mf` and `Models/Vase base.3mf` for the default bin and base. `swift run gridfinity-lite`
writes `Models/Lite bin.3mf` for the default lite bin (3 x 3 cells, 2 x 2 compartments, 125.505 x
125.505 x 45.5476 mm). The package has 302 tests in 36 suites, all passing, with 3 known issues, all
in the lite bin's `lite_1x1x6_div5x5` case, which is out of range (5 compartments in a cell).

`Tests/GridfinityModelsTests/CatalogTests.swift` runs the built executable
(`.build/debug/gridfinity-baseplate`, and `gridfinity-vase` in `VaseCatalogTests.swift`) the way the web customizer does, with
`CADOVA_CUSTOMIZER_REQUEST`, and checks the controls it lists for each plate style and sizing mode,
their defaults, ranges and order, the page text, and the downloaded 3MF. `BinCatalogTests.swift`
does the same for `gridfinity-bin`: the controls for each interior, height style and hole style,
the choices, defaults, ranges and units, and the downloaded 3MF. `LiteCatalogTests.swift` does
the same for `gridfinity-lite`: the controls for each height style, lip style, hole style and
grid size (Snap to 7 mm, Tab style, Only corners and the base divisions are listed only where
they change the part), the choices (no refined holes), defaults, ranges and steps, the
description, and the downloaded 3MF. `swift test` does not build the
executables, so run `swift build` before `swift test` after changing a `main.swift`.

The benchmark tests (`BuildTimeTests.swift` for the baseplate, `BinBuildTimeTests.swift` for the
bin, `VaseBuildTimeTests.swift` for the vase, `LiteBuildTimeTests.swift` for the lite bin) are skipped unless `GRIDFINITY_BENCH=1` is set. The
limits of the bin and the vase come from them: run
`GRIDFINITY_BENCH=1 swift test --skip-update -c release -Xswiftc -enable-testing --no-parallel --filter BinBuildTime`
(`VaseBuildTime` or `LiteBuildTime`; see the notes named above for the extra variables).

`VaseSoundnessTests.swift` builds vase bins and bases at the corners
of the ranges, as the page validates them, and checks that each part is one solid (cavities
aside) with its lowest point on the bed, that every layer of a bin has one outer outline, the one
the slicer's spiral traces (except where the original's dividers stand free, above their last
slab), and that a base has nothing but the X cross above its foot.

## Reference models

The reference harness runs the original OpenSCAD files (`gridfinity-rebuilt-baseplate.scad`, and
for cases named `bins_*` `gridfinity-rebuilt-bins.scad`, for cases named `lite_*`
`gridfinity-rebuilt-lite.scad` (also a patched copy, `Reference/generated/lite-lipfix.scad`, and a
wrapper of its pieces, `Reference/generated/lite-defs.scad`), and `gridfinity-spiral-vase.scad`) and
records each case's volume and bounding box in `Reference/reference.json`, plus an STL per case.
OpenSCAD is required, and the original source is expected at
`../../Lidded Bins/gridfinity-rebuilt-openscad/` relative to this directory.

```
python3 -I Reference/generate.py            # all cases
python3 -I Reference/generate.py thin_2x2   # one case
```

`Reference/stl` is git-ignored. The spiral vase has these additions:

- Whole-file cases (`VASE_CASES`) run the original with `-D` defines. Module cases
  (`VASE_DEFS_CASES`) run a wrapper written to `Reference/generated/vase-defs.scad`: the original
  without its top-level model call, with a selector that picks one module.
- The patched copy: `VASE_PATCHED` cases run a copy of the original with the tab rule of the
  "Differences" list. `python3 -I Reference/generate.py --check-vase-patch` runs every whole-file
  case through the original and the patched copy and reports which ones differ.
- The derived values: the selector `derived` echoes the file's derived variables (heights, tab
  counts, spacing and so on) for the cases of `DERIVED_CASES`, and the results are committed in
  `Reference/derived.json`. `VaseDerivedTests` compares `VaseGeometry`'s values with them.
- The sections: cases listed in `SECTIONS` also record horizontal cross-sections (area, loop count
  and probe lengths), sliced from the full-precision STL, which
  `expectSectionsMatchReference` (in `GridfinityTestSupport`) compares with the Swift geometry.
  The magic slices are visible in them. The whole-bin sections cross both slab parities, the
  magic slice, the hollow tab where it opens through the wall, the funnels, the dividers' top
  layer, the pinch and the lipless top. `python3 -I Reference/generate.py --section STL Z [AXIS AT FROM TO]...`
  prints one section of any ASCII STL, and `--self-test` checks the section code against a
  calibration tube.
- The image export: `GRIDFINITY_IMAGES=<dir> swift test --skip-update --filter VaseImageExport`
  writes the Swift geometry of the image cases as `<case>-swift.stl`, to be rendered against the
  OpenSCAD STL with `../LiddedBin/Reference/tools/render_section.py`.

## Web customizer pages

The repository workflow builds the web customizer pages and publishes them to GitHub Pages. The baseplate page is published at <https://xeresrazor.github.io/Cadovafinity/baseplate/>, the
standard bin page at <https://xeresrazor.github.io/Cadovafinity/bins/standard/>, the spiral vase page at <https://xeresrazor.github.io/Cadovafinity/bins/vase/> and the lite bin page at <https://xeresrazor.github.io/Cadovafinity/bins/lite/>.
