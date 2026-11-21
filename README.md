# Cadovafinity

A Gridfinity bin with a sliding lid that you can adjust in a web page, built with Swift and [Cadova](https://cadova.org).

**Web customizer: <https://xeresrazor.github.io/Cadovafinity/bins/lidded/>**

The site root, <https://xeresrazor.github.io/Cadovafinity/>, redirects to that page, so older links keep working. The workflow also publishes four customizers of the `GridfinityCustomizers` package: the baseplate at <https://xeresrazor.github.io/Cadovafinity/baseplate/>, the standard bin at <https://xeresrazor.github.io/Cadovafinity/bins/standard/>, the spiral vase bin at <https://xeresrazor.github.io/Cadovafinity/bins/vase/> and the lite bin at <https://xeresrazor.github.io/Cadovafinity/bins/lite/>, next to the lidded bin at `bins/lidded/` (all paths come from `.github/site-layout.json`).

Pick the grid size, height, compartments, finger grips and lid direction, tune the lid fit, watch the 3D preview, and download the bin, the lid or both as 3MF files for your slicer.

The design is a port of smkent's OpenSCAD model "Gridfinity Bins with Lids" to Swift. The geometry is checked against the original OpenSCAD output, with a few deliberate changes listed below.

## What you can adjust

- Grid width and depth (1 to 6 cells), and the height as 7 mm units (from 2 units), internal height or overall height.
- Compartment layout: an equal grid, or compartments of two sizes. Compartments X and Y set the number of compartments along each axis: 1 is a single open compartment, and 2 is the smallest count that adds a divider (N compartments have N minus 1 dividers).
- Lip grips (none, along X, along Y, both), lid direction (four ways) and the interior style: Minimal, Partially raised, or Flush raised for a flat floor.
- Five downloads: **Bin**, **Lid**, **Bin and lid (closed)**, **Bin and lid (separated)** (side by side on the build plate, ready to import into a slicer) and **Bin and lid (open)**.
- Colors for multi-color or multi-filament printing: four color pickers (bin, dividers, lid rim and lip, lid center). Each model downloads as separate named parts in the 3MF, so a slicer can print the dividers or the lid rim in their own color.
- Lid fit, in three controls with their original-model equivalents in the page and the READMEs:
  - **Lid clearance:** the gap between the lid and the slot on each side (default 0.20 mm).
  - **Lid chamfer:** the rise of the slot roof, and the lid's edge chamfer that follows it (default 1.4 mm).
  - **Detent interference:** how firmly the bump on the bin catches the lid (default 0.25 mm).

The fit defaults are starting values chosen from measurements of the model, then checked in cross-section. How the lid feels depends on your printer, so expect to adjust them after a test print.

### Spiral vase bin

**Web customizer: <https://xeresrazor.github.io/Cadovafinity/bins/vase/>**

A Gridfinity bin for a slicer's spiral vase mode, with dividers, label tabs, a scoop and a stacking lip, and the base that presses into the X-shaped slots in its floor. The bin is one solid and the slicer prints only its outline: hairline cuts of 0.001 mm in the model make that outline trace double walls and dividers, so the preview cannot show them. The page has two downloads, **Vase bin** and **Vase base** (print one base per slotted cell, separately).

Slicer settings for both parts: spiral vase mode, line width equal to the page's **Line width**, layer height equal to **Layer height**, bottom layers equal to **Bottom layers**, and no top layers. The page's description repeats your values. Grid size is 1 to 6 cells, height 2 to 12 units (or an internal or overall height in mm), compartments are limited to 3 per cell and to a total number of divider layers, so tall bins with thin layers allow fewer, and the bottom layers to a 5 mm floor. See the [`GridfinityCustomizers` README](GridfinityCustomizers/README.md) for every control.

### Baseplate

The baseplate page has a plate style (thin, weighted, skeletonized, screw together, screw together minimal), and a size set by **Grid width** and **Grid depth** in cells or by **Drawer width** and **Drawer depth** in mm, with **Align width** and **Align depth** placing the padding. **Magnet holes** and **Screw holes** (none, countersink, counterbore) apply to styles with a floor. The screw together styles add **Screw diameter**, **Screw head diameter**, **Screw spacing** and **Screws per cell**. **Color** sets the color of the part in the 3MF.

### Standard bin

The standard bin page is a port of `gridfinity-rebuilt-bins.scad`. **Grid width** and **Grid depth** (0.5 to 6 cells) and a height as 7 mm units, internal height or overall height set the size. **Lip style** keeps or removes the stacking lip. **Interior** is Compartments (1 to 8 per axis, at most 4 per grid cell, and along Y at most 2 per grid cell with a scoop under a tab across the compartment, with a label **Tab style** and a **Scoop**), Cylinders (1 to 10 per axis, at most 100 pairs overlapping along their axis, with diameter, height, recess depth and orientation) or Solid (with an **Internal block height**). The storage height, from the top of the feet to the top of the wall, is 9 to 79 mm with the regular lip in every height style; **No lip** gives 9 to 75.45 mm with the overall height, and **No lip (same height)** adds the lip's 3.55 mm (12.55 to 82.55 mm, up to 86 mm with snapping to 7 mm). **Holes** sets the style under each foot, with **Only corners** for the magnet styles, and **Base division X** and **Y** (Auto, 1 or 2) split each cell into smaller feet. **Color** sets the color of the part in the 3MF. Differences from the original are listed in the `GridfinityCustomizers` README.

### Lite bin

The lite bin page is a port of `gridfinity-rebuilt-lite.scad`: a bin with hollow feet, so the compartments reach down into them, which uses less plastic. **Grid width** and **Grid depth** (0.5 to 4 cells) and a height as 7 mm units, internal height or overall height set the size, and **Lip style** keeps or removes the stacking lip. **Compartments X** and **Y** (1 to 4 per axis, at most 4 per grid cell, and 2 per cell along Y under center tabs on compartments over 53.2 mm wide, so no tab comes loose) come with a label **Tab style**; the lite bin has no scoop. **Holes** (none, magnet, magnet and screw, or with a printable slit) sets the style under each foot, with **Only corners** for the hole styles, **Base division X** and **Y** (Auto or 1, listed along a grid size that ends in a half cell) and **Bottom thickness** (0.4 to 5 mm), the floor under the hollow. **Color** sets the color of the part in the 3MF. The limits are provisional, since they rest on native build times and no browser timings exist yet. Differences from the original and the limits are in the `GridfinityCustomizers` README.

## Differences from the original

- The customizer offers heights from 2 units. A 1 unit bin does not work in the original model either: its compartments end below the top of the interior base grid and are sealed under a solid top.
- The customizer offers 1 to 12 compartments per axis. The original model's `divx` and `divy` of 0 (a solid block) is not offered.
- The bin slice (`binSlice`) is a hollow ring. The original OpenSCAD model produces a solid block there because of an empty-children quirk.
- The lid fit is tighter, the slot roof and lid chamfer are larger, and the detent is a seated catch. The `openSCADOriginal` preset in the code reproduces the original geometry exactly, and the reference tests use it.
- The custom compartment pattern, which needs editing the source, is not included. The web page cannot offer it.
- The Flush raised interior style, a flat floor at the top of the base feet, is an addition. The original offers Minimal and Partially raised.

## Repository

| Folder | Contents |
|---|---|
| [`LiddedBin/`](LiddedBin/README.md) | The lidded bin: model library, the `lidded-bin` executable that defines the customizer, and the OpenSCAD reference generator. 120 tests. |
| [`GridfinityCustomizers/`](GridfinityCustomizers/README.md) | Customizers for the standard Gridfinity components, the baseplate, the standard bin, the spiral vase bin and the lite bin: the `GridfinityModels` library and the `gridfinity-baseplate`, `gridfinity-bin`, `gridfinity-vase` and `gridfinity-lite` executables that define their pages. 302 tests. |
| [`GridfinityRebuilt/`](GridfinityRebuilt/README.md) | A Swift/Cadova port of the core of [gridfinity-rebuilt-openscad](https://github.com/kennetek/gridfinity-rebuilt-openscad), plus `GridfinityTestSupport`, the helpers that compare geometry with OpenSCAD output. 110 tests. |
| `docs/superpowers/` | Design notes, specs and implementation plans. |
| `.github/workflows/customizer.yml` | Builds every customizer listed in `.github/site-layout.json` in parallel jobs, assembles one site with `.github/scripts/assemble-site.sh` and publishes it to GitHub Pages on every push to `main`. |
| `.github/site-layout.json` | The list of customizers: id, package, product and the page's path on the site. |

## Build and test

Requires macOS 15 and Swift 6.3 (the packages use `swift-tools-version: 6.3`).

```
cd LiddedBin
swift build
swift run lidded-bin        # writes the Bin, Lid and open assembly 3MF files to Models/
swift test
```

Tests that compare against OpenSCAD need [OpenSCAD](https://openscad.org) installed. Generate the reference meshes once with `python3 -I Reference/generate.py` in `LiddedBin` (and in `GridfinityRebuilt`); the generated STL files are git-ignored. See each package's README for details.

To build the customizer page locally you need the Swift 6.4.0 toolchain from swift.org, then `swift package generate-customizer` in `LiddedBin`. The GitHub workflow does this for each customizer on every push to `main`. `bash .github/scripts/test-assemble-site.sh` tests the site assembly (it needs `jq`).

## Licenses and credits

- **LiddedBin** is a port of "Gridfinity Bins with Lids" by smkent (GitHub) / bulbasaur0 (Printables), licensed under [Creative Commons Attribution 4.0](https://creativecommons.org/licenses/by/4.0/). See `LiddedBin/LICENSE` for the attribution and the list of changes.
- **GridfinityRebuilt** is MIT licensed, and its `LICENSE` carries the notices of gridfinity-rebuilt-openscad (Kenneth Hodson) and of Gridfinity (Zachary Freedman and Voidstar Lab LLC).
- **GridfinityCustomizers** (the baseplate, standard bin, spiral vase and lite bin pages) is MIT licensed: its pages port `gridfinity-rebuilt-baseplate.scad`, `gridfinity-rebuilt-bins.scad`, `gridfinity-spiral-vase.scad` and `gridfinity-rebuilt-lite.scad` from [gridfinity-rebuilt-openscad](https://github.com/kennetek/gridfinity-rebuilt-openscad) by Kenneth Hodson, on the Gridfinity system by Zachary Freedman and Voidstar Lab LLC. Its `LICENSE` carries both notices.
- [Cadova](https://github.com/tomasf/Cadova) and its dependencies are listed on the customizer page under its licenses link.

Ported by David Green.
