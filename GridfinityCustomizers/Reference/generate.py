"""Runs OpenSCAD on gridfinity-rebuilt-baseplate.scad, gridfinity-rebuilt-bins.scad and gridfinity-rebuilt-lite.scad for each reference case and records volume and bounding box.

The baseplate file, the bins file and the lite file run their model at include time, so they are
run directly with -D overrides.
Cases in DEFS_CASES test the cutter modules on their own. They run a wrapper written to
Reference/generated/baseplate-defs.scad at run time (the original is never edited): the baseplate
source with its top-level gridfinityBaseplate call removed, its includes made absolute, and a
`case` selector appended; see defs_scad().
Cases in LIPFIX_CASES run a patched copy of the bins file, Reference/generated/bins-lipfix.scad,
that passes the lip style to gridfinityInit; see lipfix_scad().
Cases in LITE_LIPFIX_CASES run the same patch of the lite file, Reference/generated/lite-lipfix.scad;
see lite_lipfix_scad(). Cases in LITE_PIECE_CASES run Reference/generated/lite-defs.scad, the lite
file without its model call plus modules for the pieces of gridfinityLite; see lite_defs_scad().

Volume and bounds are measured on OpenSCAD's full-precision ASCII STL. The STL kept in
Reference/stl/ for the symmetric-difference check then has every coordinate rounded to float32,
which is what a binary STL stores. OpenSCAD's double-precision output mixes float32-rounded and
exact vertices on shared planes, which leaves sliver triangles about 1e-10 mm thick. When Cadova
imports such a mesh, Manifold's topology cleanup can collapse vertices next to those slivers and
change the solid. With float32 coordinates the slivers collapse to exact duplicates and the import
keeps the solid. Cases in FULL_PRECISION keep the unrounded file instead.

The script also runs gridfinity-spiral-vase.scad directly with -D overrides (VASE_CASES) and
through a definitions wrapper that removes its top-level model call (VASE_DEFS_CASES). Cases in
VASE_PATCHED run a copy with the tab gate of QV1 (vase_patched_scad()); --check-vase-patch runs
every VASE_CASES case through both files and reports which ones the patch changes.

Cases in SECTIONS also record horizontal cross-sections (area, loop count, probe lengths), sliced
from the full-precision STL with section(); GridfinityTestSupport's expectSectionsMatchReference
compares them with the Swift geometry.

Usage: python3 -I Reference/generate.py [case ...]   (default: all cases)
       python3 -I Reference/generate.py --self-test   (checks section() on calib_tube_slit)
       python3 -I Reference/generate.py --section STL Z [AXIS AT FROM TO]...
       python3 -I Reference/generate.py --check-vase-patch
"""
import json
import struct
import re
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCAD = (HERE / "../../../Lidded Bins/gridfinity-rebuilt-openscad/gridfinity-rebuilt-baseplate.scad").resolve()
BINS_SCAD = (HERE / "../../../Lidded Bins/gridfinity-rebuilt-openscad/gridfinity-rebuilt-bins.scad").resolve()
VASE_SCAD = (HERE / "../../../Lidded Bins/gridfinity-rebuilt-openscad/gridfinity-spiral-vase.scad").resolve()

# Spiral vase cases that run the original file with -D defines. Name -> defines.
VASE_CASES = {
    "vase_default": [],
}

# Spiral vase module cases. They run Reference/generated/vase-defs.scad (vase_defs_scad()): the
# vase source without its top-level model call, with a selector appended. Name -> (selector, defines).
VASE_DEFS_CASES = {}

# Cases from a patched copy of the vase file (vase_patched_scad(), Task 13). Name -> defines.
VASE_PATCHED = {}

# Cases with a scad text of their own, written to Reference/generated/<name>.scad. Name -> text.
CALIBRATION_CASES = {}

# Cross-sections recorded with a case (Task 3): name -> [(z, [(axis, at, from, to), ...]), ...].
SECTIONS = {}

# The section calibration tube: a 10 x 10 x 4 tube with 1 mm walls, centered, cut through its +X
# wall by a 0.001 mm slit at y = 0 to 0.001 from z = -1 up. SectionTests (GridfinityRebuilt) and
# SectionCalibrationTests build the same tube in Swift.
CALIBRATION_CASES["calib_tube_slit"] = (
    "difference() {\n"
    "    cube([10, 10, 4], center = true);\n"
    "    cube([8, 8, 5], center = true);\n"
    "    translate([0, 0, -1]) cube([10, 0.001, 10]);\n"
    "}\n"
)
TUBE_PROBES = [("x", 0.0005, 3, 6), ("x", 2, 3, 6), ("y", 4.5, -1, 1)]
SECTIONS["calib_tube_slit"] = [(-1.5, TUBE_PROBES), (0.5, TUBE_PROBES)]

# The vase shell (Task 5): block_vase, and block_vase_base with the scoop off and style_tab=6
# (so n_st = 6), which is exactly the floor, the wall and the magic slice.
VASE_DEFS_CASES.update({
    "m_vase": ("vase", []),
    "m_shell": ("shell", ["enable_scoop_chamfer=false", "style_tab=6"]),
    "m_shell_nolip": ("shell", ["enable_scoop_chamfer=false", "style_tab=6", "enable_lip=false"]),
    "m_shell_2x3_nozzle04": ("shell", ["enable_scoop_chamfer=false", "style_tab=6", "gridx=2", "gridy=3",
                                       "nozzle=0.4", "layer=0.2"]),
})
# The magic slice runs along +X at y = 0 to 0.001 from z = d_bottom + 0.001. Heights: just below
# its start (inside the 0.001 mm band above the floor), just above it, and mid-wall. Probes: across
# the +X wall through the slice, and beside it as a control.
SLICE_1X = [("x", 0.0005, 15, 25), ("x", 2.0, 15, 25)]
SECTIONS["m_shell"] = [(1.0505, SLICE_1X), (1.0515, SLICE_1X), (10.325, SLICE_1X)]
SECTIONS["m_shell_nolip"] = [(1.0505, SLICE_1X), (1.0515, SLICE_1X), (10.325, SLICE_1X)]
SECTIONS["m_shell_2x3_nozzle04"] = [(0.6005, [("x", 0.0005, 35, 45)]), (0.6015, [("x", 0.0005, 35, 45)]),
                                    (10.3, [("x", 0.0005, 35, 45)])]

# The tabs (Task 6): the tab cutter of gridfinityVase (lines 109 to 112) for every tab style, the
# tab solids of block_vase_base (lines 386 to 395) and block_tab. With gridx=3 n_divx=2, d_edge is
# 6.125: styles 2 to 5 keep their 42 mm tabs, style 1 gives two broken tabs, style 0 one tab.
for n in range(6):
    VASE_DEFS_CASES[f"m_tab_cutter_s{n}"] = ("tab_cutter", ["gridx=3", "n_divx=2", f"style_tab={n}"])
VASE_DEFS_CASES.update({
    "m_tab_solids_s2": ("tab_solids", ["gridx=3", "n_divx=2", "style_tab=2"]),
    "m_tab_solids_s0_tab36": ("tab_solids", ["gridx=2", "n_divx=3", "style_tab=0", "a_tab=36"]),
    "m_block_tab": ("block_tab", ["gridx=2"]),
})

# The scoop and front inset (Task 7): the scoop ramp of block_vase_base (lines 375 to 383), the
# scoop wall of gridfinityVase (lines 115 to 120) and block_inset (lines 409 to 437).
VASE_DEFS_CASES.update({
    "m_scoop_ramp": ("scoop_ramp", []),
    # bottom_layer = 0 puts the ramp at z = 0 (Q16); nozzle = 0.4 shows the 0.6 literal (QV2).
    "m_scoop_ramp_2x2_bottom0": ("scoop_ramp", ["gridx=2", "gridy=2", "bottom_layer=0", "nozzle=0.4", "layer=0.2"]),
    "m_scoop_wall": ("scoop_wall", ["gridx=2"]),
    "m_inset": ("inset", []),
    "m_inset_3x2": ("inset", ["gridx=3", "gridy=2", "gridz=4"]),
})

# The funnels (Task 8): profile_tabscoop (lines 466 to 468) and both funnel pieces placed as in
# gridfinityVase (lines 122 to 125 and 136 to 139). gridx=2 n_divx=1 style_tab=0: me = 55.9, two
# funnels from gridx; gridx=3 n_divx=2 style_tab=2: me = 35.15, one funnel per auto tab.
VASE_DEFS_CASES.update({
    "m_tabscoop": ("tabscoop", ["gridx=3", "n_divx=2"]),
    "m_funnel_out_2x1_s0": ("funnel_out", ["gridx=2", "n_divx=1", "style_tab=0"]),
    "m_funnel_in_2x1_s0": ("funnel_in", ["gridx=2", "n_divx=1", "style_tab=0"]),
    "m_funnel_out_3x1_s2": ("funnel_out", ["gridx=3", "n_divx=2", "style_tab=2"]),
    "m_funnel_in_3x1_s2": ("funnel_in", ["gridx=3", "n_divx=2", "style_tab=2"]),
})

# The dividers (Task 9): block_divider (lines 265 to 320) and block_divider_edgecut (322 to 328).
# Slab k spans z = d_bottom + layer * k to d_bottom + layer * (k + 1): even slabs reach the -Y
# wall, odd slabs the +Y wall. For the 1x1 default, z = 10.325 is mid-slab 26 and 10.675 mid-slab
# 27. The probes cross the -Y clearance (inner wall face y = -19.55 to -19.45) and the +Y
# clearance (17.804 to the scoop wall at 17.904).
VASE_DEFS_CASES.update({
    "m_divider": ("divider", []),
    "m_divider_broken_noscoop": ("divider", ["gridx=2", "n_divx=3", "style_tab=1", "enable_scoop_chamfer=false"]),
    "m_divider_nozzle04": ("divider", ["nozzle=0.4", "layer=0.2", "gridz=4"]),
    "m_divider_edgecut": ("divider_edgecut", []),
    # layer = 0.25 puts the last slab's limit 0.025 above slab 144 (k * layer < 36.025), so the
    # slab count depends on the 0.1 margin; style_tab = 6 keeps the top slabs clear of the tab.
    "m_divider_layer025": ("divider", ["layer=0.25", "style_tab=6"]),
})
GAPS_1X = [("x", -19.5, -3, 3), ("x", 17.854, -3, 3)]
SECTIONS["m_divider"] = [(10.325, GAPS_1X), (10.675, GAPS_1X)]
# The last two slabs: 143 (odd, +Y) at z = 36.625 and 144 (even, -Y) at z = 36.875.
SECTIONS["m_divider_layer025"] = [(36.625, GAPS_1X), (36.875, GAPS_1X)]

# The pinch and X cutouts (Task 10): block_pinch (lines 230 to 251), profile_x (526 to 539) and
# block_x (541 to 554). block_x on 5 x 3 cells cuts 15 (all), 4 (corners), 12 (edges) or 6 (auto)
# cells; style 4 cuts nothing, and OpenSCAD cannot export an empty model, so it has no case.
VASE_DEFS_CASES.update({
    "m_pinch": ("pinch", []),
    "m_pinch_2x1_nozzle04": ("pinch", ["gridx=2", "nozzle=0.4"]),
    # The corner square (line 248) starts at x = d_wall2 - 2 * nozzle - 2 * d_clear and the
    # shrunk lip reaches about x = 1.9 - nozzle * sqrt(2), so it cuts only above nozzle 0.76.
    "m_pinch_nozzle10": ("pinch", ["nozzle=1.0"]),
    "m_profile_x": ("profile_x", []),
    "m_profile_x_base": ("profile_x_base", ["nozzle=0.4"]),
    # At 64 segments the circle has vertices at 0, 90, 180 and 270 degrees, so the minkowski's
    # straight edges sit at the full radius and it equals a round offset. At 45 segments they
    # sit at the apothem, which tells the exact minkowski from a round offset.
    "m_profile_x_fn45": ("profile_x", ["$fn=45"]),
})
for n in range(4):
    VASE_DEFS_CASES[f"m_block_x_{n}"] = ("block_x", ["gridx=5", "gridy=3", f"style_base={n}"])

# The whole bin (Task 11): gridfinityVase (lines 102 to 154), run from the vase file itself.
VASE_CASES.update({
    "vase_default": [],
    "vase_2x1_div3_broken": ["gridx=2", "n_divx=3", "style_tab=1", "nozzle=0.4", "layer=0.2"],
    "vase_3x1_div2_auto": ["gridx=3", "n_divx=2", "style_tab=2", "style_base=1"],
    "vase_3x1_div2_left_tab36": ["gridx=3", "n_divx=2", "style_tab=5", "a_tab=36", "gridz_define=2", "gridz=50"],
    "vase_2x2_center_nolip": ["gridx=2", "gridy=2", "n_divx=1", "style_tab=4", "enable_lip=false"],
    "vase_plain_internal_snap": ["enable_scoop_chamfer=false", "enable_funnel=false", "enable_inset=false",
                                 "enable_pinch=false", "gridz_define=1", "gridz=30", "enable_zsnap=true",
                                 "gridx=2", "n_divx=3"],
    "vase_short_bottomless": ["gridz=3", "bottom_layer=0", "style_base=4"],
    "vase_internal12": ["gridz_define=1", "gridz=12"],
    # The thinnest margins of the limits (Task 17): at line width 1.0 the pinch's corner cut
    # keeps 0.346 mm, and three broken tabs on one cell leave a 1.0 mm cutter.
    "vase_1x1_div3_broken_nozzle10": ["n_divx=3", "style_tab=1", "nozzle=1.0", "layer=0.6"],
})
# Heights mid-slab; probes through the magic slice at the +X wall and through both divider
# clearances.
SECTIONS["vase_default"] = [
    (1.0505, SLICE_1X), (1.0515, SLICE_1X),
    (10.325, [("x", 0.0005, 15, 25), *GAPS_1X]), (10.675, [("x", 0.0005, 15, 25), *GAPS_1X]),
]
# Through the features above the dividers' first layers, in 6-unit bins (d_height 37, layer 0.35,
# d_bottom 1.05, tab wedge from 18.724 to 39.1 with its middle at 28.912): z 28.875 (mid-slab)
# crosses the hollow tab where it opens through the -Y wall, z 36.95 is just under d_height
# (the dividers' free top layer, or a lipless bin's top), z 38.72 is just above the pinch's mirror
# line (d_height + 1.7) and z 23.975 (mid-slab) crosses the funnels under the tabs. The y probes
# run through the -Y wall, the tab and its opening, beside the dividers.
TAB_PROBE_1X = [("y", 5.3, -21.5, -5)]
SECTIONS["vase_default"] += [(28.875, TAB_PROBE_1X), (36.95, TAB_PROBE_1X), (38.72, TAB_PROBE_1X)]
# Auto tabs on 3 cells with 2 compartments: tabs 42 mm wide centered at x = -31.375 - d_edge and
# 31.375 + d_edge, with funnels under them; the divider is at x = 0.
TAB_PROBES_3X = [("y", -35.0, -21.5, -5), ("y", 20.0, -21.5, -5)]
SECTIONS["vase_3x1_div2_auto"] = [(23.975, TAB_PROBES_3X), (28.875, TAB_PROBES_3X), (36.95, TAB_PROBES_3X),
                                  (38.72, TAB_PROBES_3X)]
# No lip: the bin ends at d_height = 37 (the top box of lines 141 to 142), and the pinch (QV6)
# nicks the top of the outer wall. One compartment, a centered tab on the -Y wall at y = -41.75.
TAB_PROBE_2X2 = [("y", 3.3, -42.5, -25), ("x", 20.0, 38, 42.5)]
SECTIONS["vase_2x2_center_nolip"] = [(28.875, TAB_PROBE_2X2), (36.6, TAB_PROBE_2X2), (36.95, TAB_PROBE_2X2)]
# nozzle 0.4, layer 0.2, d_bottom 0.6; dividers at x = +-13.917; the +X wall at x = 41.75.
GAPS_2X_DIV3 = [("x", 0.0005, 35, 45), ("x", -19.9, 10, 18), ("x", 17.854, 10, 18)]
SECTIONS["vase_2x1_div3_broken"] = [(8.7, GAPS_2X_DIV3), (8.9, GAPS_2X_DIV3)]
# No floor: everything below layer + 0.01 = 0.36 is cut; the slice starts at d_bottom + 0.001.
SECTIONS["vase_short_bottomless"] = [(0.3, []), (0.4, [("x", 0.0005, 15, 25), *GAPS_1X])]

# The separate base (Task 12): gridfinityBaseVase (lines 156 to 201) with block_base_blank (216 to
# 228) and block_magnet_blank (203 to 214). vase_base_plain also sets gridx and gridz, which the
# Swift base never reads (Q17).
VASE_CASES.update({
    "vase_base": ["type=1"],
    "vase_base_plain": ["type=1", "enable_holes=false", "style_base=4", "nozzle=0.4", "layer=0.2",
                        "bottom_layer=4", "gridx=3", "gridz=4"],
})
VASE_DEFS_CASES.update({
    "m_base_blank": ("base_blank", []),
    "m_base_blank_inner": ("base_blank_inner", ["nozzle=0.4"]),
    "m_magnet_boss": ("magnet_boss", []),
    "m_magnet_hole": ("magnet_hole", []),
})
# The base's floor ends at -h_base + d_bottom = -3.95 and its hollow and slice start 0.01 higher.
# The slice runs along -X at y = 0 to 0.001.
BASE_PROBES = [("x", 0.0005, -25, -15), ("x", 2.0, -25, -15)]
# z 0.5 is through the X cross on top: profile_x(0.1) against profile_x(0.2) changes its volume
# by about 0.027 mm^3, under the symmetric difference limit, but its area by 0.026 mm^2.
SECTIONS["vase_base"] = [(-3.9455, BASE_PROBES), (-3.935, BASE_PROBES), (-2.0, BASE_PROBES), (0.5, [])]

# The tab gate (Task 13, QV1): line 87 of the vase file, patched in vase_patched_scad().
VASE_GATE = "n_st = gridz <= 3 ? 6 :"
# QV1: also no tabs when the wedge's lowest point, d_height + 2.1 - 2 * d_tabh * sin(a_tab), is below the bed.
VASE_GATE_PATCHED = "n_st = (gridz <= 3 || d_height + 2.1 - 2*d_tabh*sin(a_tab) < 0) ? 6 :"
VASE_PATCHED["vase_internal12_patched"] = ["gridz_define=1", "gridz=12"]

# The vase file's top-level model call (lines 69 to 71), removed in the definitions wrapper.
VASE_TOP_LEVEL = (
    'color("tomato")\n'
    'if (type != 0) gridfinityBaseVase(); // Generate a single base\n'
    'else gridfinityVase(); // Generate the bin\n'
)
VASE_INCLUDE = "include <gridfinity-rebuilt-utility.scad>"

# The module selector appended to the wrapper; `case` is set with -D. Later tasks add lines.
VASE_SELECTOR = """
case = "";
if (case == "derived") {
    echo(derived = [d_bottom, x_l, dht, d_height, f2c, me, m, d_ramp, d_edge, n_st, n_x, spacing, shift,
                    shiftauto(1, n_x), shiftauto(n_x, n_x)]);
    cube(1);
}
if (case == "vase") block_vase();
if (case == "shell") { $dh = d_height; block_vase_base(); }
if (case == "tab_cutter") { $dh = d_height;
    transform_style() transform_vtab_base((n_st<2?gridx*l_grid/n_x-0.5-r_fo1:d_tabw)-nozzle*4)
    block_tab_base(-nozzle*sqrt(2)); }
if (case == "tab_solids") { $dh = d_height;
    translate([-(n_x-1)*spacing/2,0,0]) for (i = [1:n_x]) translate([(i-1)*spacing,0,0])
    translate([shiftauto(i,n_x)*d_edge + shift*d_edge,0,0])
    intersection() { block_vase(); transform_vtab_base(n_st<2?gridx*l_grid/n_x-0.5-r_fo1:d_tabw) profile_tab(); } }
if (case == "block_tab") { $dh = d_height; block_tab(0.1); }
if (case == "scoop_ramp") transform_scoop() polygon([[0,0],[d_ramp,d_ramp],[d_ramp,d_ramp+0.6/sqrt(2)],[-0.6/sqrt(2),0]]);
if (case == "scoop_wall") intersection() { block_vase();
    translate([0,gridy*l_grid/2-0.25-d_wall2/2,d_height/2+0.1]) cube([gridx*l_grid,d_wall2,d_height-0.2],center=true); }
if (case == "inset") block_inset();
if (case == "tabscoop") profile_tabscoop(m);
if (case == "funnel_out") { $dh = d_height;
    pattern_linear((n_st==0?n_divx>1?n_divx:gridx:1), 1, (gridx*l_grid-r_fo1)/(n_st==0?n_divx>1?n_divx:gridx:1))
    transform_funnel() block_funnel_outside(); }
if (case == "funnel_in") { $dh = d_height;
    pattern_linear((n_st==0?n_divx>1?n_divx:gridx:1), 1, (gridx*l_grid-r_fo1)/(n_st==0?n_divx>1?n_divx:gridx:1))
    transform_funnel() block_funnel_inside(); }
if (case == "divider") { $dh = d_height; block_divider(); }
if (case == "divider_edgecut") { $dh = d_height; block_divider_edgecut(); }
if (case == "pinch") { $dh = d_height; block_pinch(); }
if (case == "profile_x") linear_extrude(1) profile_x();
if (case == "profile_x_base") linear_extrude(1) profile_x(0.1);
if (case == "block_x") block_x();
if (case == "base_blank") block_base_blank(0);
if (case == "base_blank_inner") block_base_blank(nozzle*4);
if (case == "magnet_boss") block_magnet_blank(nozzle);
if (case == "magnet_hole") block_magnet_blank(0, false);
"""
DERIVED_OUT = HERE / "derived.json"
DERIVED_FIELDS = ["d_bottom", "x_l", "dht", "d_height", "f2c", "me", "m", "d_ramp", "d_edge",
                  "n_st", "n_x", "spacing", "shift", "shiftauto_first", "shiftauto_last"]

# The vase file's derived values (lines 76 to 99), echoed by the selector "derived". Name -> defines.
DERIVED_CASES = {
    "derived_default": [],
    "derived_short": ["gridz=3"],
    "derived_1x1_auto_narrow": ["n_divx=2", "style_tab=2"],
    "derived_3x1_broken_single": ["gridx=3", "n_divx=1", "style_tab=1"],
    "derived_3x1_auto": ["gridx=3", "n_divx=2", "style_tab=2"],
    "derived_3x1_right": ["gridx=3", "n_divx=2", "style_tab=3"],
    "derived_3x1_left": ["gridx=3", "n_divx=2", "style_tab=5"],
    "derived_internal_snap": ["gridz_define=1", "gridz=20", "enable_zsnap=true"],
    "derived_external_lip": ["gridz_define=2", "gridz=40"],
    "derived_external_nolip": ["gridz_define=2", "gridz=40", "enable_lip=false"],
    "derived_external_snap": ["gridz_define=2", "gridz=40", "enable_zsnap=true"],
    "derived_bottom0": ["bottom_layer=0"],
    "derived_nozzle04": ["nozzle=0.4", "layer=0.2", "gridx=2", "n_divx=3"],
    "derived_4x1_wide": ["gridx=4", "n_divx=1"],
    "derived_tab36_center": ["a_tab=36", "gridx=3", "n_divx=2", "style_tab=4"],
}
LITE_SCAD = (HERE / "../../../Lidded Bins/gridfinity-rebuilt-openscad/gridfinity-rebuilt-lite.scad").resolve()
OUT = HERE / "reference.json"
GENERATED_DIR = HERE / "generated"
STL_DIR = HERE / "stl"
OPENSCAD = "/opt/homebrew/bin/openscad"
FN = 64  # keep equal to the segment count used by GridfinityTestSupport measure()

# Case name -> list of NAME=VALUE defines, each passed as -D NAME=VALUE (strings quoted).
CASES = {
    "thin_2x2": ['gridx=2', 'gridy=2', 'style_plate=0'],
    "weighted_2x2": ['gridx=2', 'gridy=2', 'style_plate=1', 'enable_magnet=true', 'style_hole=2'],
    "skeleton_2x2": ['gridx=2', 'gridy=2', 'style_plate=2', 'enable_magnet=true', 'style_hole=2'],
    "skeleton_countersink_nomagnet": [
        'gridx=2', 'gridy=1', 'style_plate=2', 'enable_magnet=false', 'style_hole=1',
    ],
    "skeleton_noholes_nomagnet": [
        'gridx=1', 'gridy=1', 'style_plate=2', 'enable_magnet=false', 'style_hole=0',
    ],
    "screw_together_2x3": ['gridx=2', 'gridy=3', 'style_plate=3', 'n_screws=2'],
    "screw_together_minimal_2x2": ['gridx=2', 'gridy=2', 'style_plate=4'],
    "fit_x_drawer": ['gridx=0', 'gridy=2', 'distancex=150', 'fitx=0.5', 'style_plate=0'],
    "fit_both_drawer": [
        'gridx=0', 'gridy=0', 'distancex=130', 'distancey=95', 'fitx=-1', 'fity=1', 'style_plate=1',
    ],
    "weighted_magnet_off": ['gridx=2', 'gridy=2', 'style_plate=1', 'enable_magnet=false', 'style_hole=0'],
    "cutter_weight": ['case="cutter_weight"'],
    "cutter_skeleton": ['case="cutter_skeleton"'],
    "cutter_countersink": ['case="cutter_countersink"'],
    "cutter_counterbore": ['case="cutter_counterbore"'],
    "cutter_screws_2x3_n2": [
        'case="cutter_screws_2x3_n2"',
        'd_screw=3.35', 'd_screw_head=5', 'screw_spacing=0.5', 'n_screws=2',
    ],
    "cutter_holes_pattern": ['case="cutter_holes_pattern"'],
}

# Whole bins: gridfinity-rebuilt-bins.scad run directly with -D defines (it builds its model on
# include). Case name -> list of NAME=VALUE defines. The file's defaults apply otherwise: 3x2x6,
# style_hole = 4, style_tab = 1, scoop = 1, a solid interior.
_LIP_MODE2 = ['gridx=2', 'gridy=1', 'divx=2', 'divy=1', 'gridz_define=2', 'gridz=40', 'style_hole=0']
_DIV2X1 = ['gridx=2', 'gridy=1', 'gridz=3', 'divx=2', 'divy=1', 'style_hole=0']
BIN_CASES = {
    "bins_default": [],
    "bins_1x1x3_holes1": ['gridx=1', 'gridy=1', 'gridz=3', 'style_hole=1'],
    "bins_1x1x3_holes3": ['gridx=1', 'gridy=1', 'gridz=3', 'style_hole=3'],
    "bins_2x1x3_div2x1": _DIV2X1,
    "bins_3x2x6_div3x2_full": ['divx=3', 'divy=2', 'style_tab=0', 'style_hole=0'],
    **{
        f"bins_2x2x6_div1x1_tab{n}": ['gridx=2', 'gridy=2', 'divx=1', 'divy=1', f'style_tab={n}', 'style_hole=0']
        for n in (2, 3, 4, 5)
    },
    "bins_6x1x6_div3x1_auto": ['gridx=6', 'gridy=1', 'divx=3', 'divy=1', 'style_hole=0'],
    "bins_2x2x2_div2x2": ['gridx=2', 'gridy=2', 'gridz=2', 'divx=2', 'divy=2', 'style_hole=0'],
    "bins_noscoop": ['gridx=2', 'gridy=1', 'gridz=3', 'divx=2', 'divy=1', 'scoop=0', 'style_hole=0'],
    "bins_scoop05_zsnap": [
        'gridx=2', 'gridy=2', 'divx=2', 'divy=2', 'scoop=0.5',
        'gridz_define=1', 'gridz=20', 'enable_zsnap=true', 'style_hole=0',
    ],
    "bins_lip1_mode2": _LIP_MODE2 + ['style_lip=1'],
    "bins_lip2_mode2": _LIP_MODE2 + ['style_lip=2'],
    "bins_lip1_mode2_fixed": _LIP_MODE2 + ['style_lip=1'],
    "bins_lip2_mode2_fixed": _LIP_MODE2 + ['style_lip=2'],
    "bins_lip0_patched": _DIV2X1,
    "bins_1x1x6_div4x4": ['gridx=1', 'gridy=1', 'divx=4', 'divy=4', 'style_hole=0'],
    # Q30: what validation makes of a 4 x 4 request, with every pocket open
    "bins_1x1x6_div4x2": ['gridx=1', 'gridy=1', 'divx=4', 'divy=2', 'style_hole=0'],
    # A filleted cutter clipped by a 0.5-cell bin, with 2 x 2 compartments in 0.5 x 0.5 cells
    "bins_0_5x0_5x2_div2x2": ['gridx=0.5', 'gridy=0.5', 'gridz=2', 'divx=2', 'divy=2', 'style_hole=0'],
    "bins_half_0_5": ['gridx=0.5', 'gridy=1', 'gridz=3', 'divx=1', 'divy=1', 'style_hole=0'],
    "bins_corners_half": ['gridx=1.5', 'gridy=1', 'style_hole=2', 'only_corners=true', 'divx=1', 'divy=1'],
    "bins_corners_refined": ['gridx=2', 'gridy=2', 'gridz=3', 'style_hole=4', 'only_corners=true'],
    "bins_corners_style0": ['gridx=1', 'gridy=1', 'gridz=3', 'style_hole=0', 'only_corners=true'],
    "bins_divbase2_holes": ['gridx=1', 'gridy=1', 'gridz=3', 'div_base_x=2', 'div_base_y=2', 'style_hole=1'],
    "bins_divbase2_noholes": ['gridx=1', 'gridy=1', 'gridz=3', 'div_base_x=2', 'div_base_y=2', 'style_hole=0'],
    "bins_cyl_x": [
        'gridx=2', 'gridy=1', 'cdivx=2', 'cdivy=1', 'cd=12', 'ch=10', 'c_depth=1', 'c_orientation=0', 'style_hole=0',
    ],
    "bins_cyl_z": [
        'gridx=2', 'gridy=2', 'cdivx=3', 'cdivy=2', 'cd=10', 'ch=5', 'c_depth=2', 'c_orientation=2', 'style_hole=0',
    ],
    "bins_internal_div": ['divx=2', 'divy=2', 'height_internal=10', 'style_hole=0'],
    "bins_internal_solid": ['height_internal=10', 'style_hole=0'],
}
CASES.update(BIN_CASES)

# Bin cases run on the patched copy written by lipfix_scad() instead of the bins file.
LIPFIX_CASES = {"bins_lip1_mode2_fixed", "bins_lip2_mode2_fixed", "bins_lip0_patched"}

# Lite bins: gridfinity-rebuilt-lite.scad run directly with -D defines (it builds its model on
# include). The file's defaults apply otherwise: 3x3x6, divx = divy = 2, style_tab = 1,
# style_hole = 0, bottom_layer = 1, style_lip = 0, gridz_define = 0.
_LITE_1X1X3 = ['gridx=1', 'gridy=1', 'gridz=3', 'divx=1', 'divy=1']
_LITE_1X1X6 = ['gridx=1', 'gridy=1', 'divx=1', 'divy=1']
_LITE_2X1 = ['gridx=2', 'gridy=1', 'divx=2', 'divy=1']
_LITE_2X1X3 = ['gridx=2', 'gridy=1', 'gridz=3', 'divx=2', 'divy=1']
_LITE_LIP_MODE2 = _LITE_2X1 + ['gridz_define=2', 'gridz=40']
LITE_CASES = {
    "lite_default": [],
    "lite_1x1x3_div1": _LITE_1X1X3,
    "lite_1x1x6_div1": _LITE_1X1X6,
    "lite_2x1x3_div2x1": _LITE_2X1X3,
    "lite_holes1": _LITE_2X1 + ['style_hole=1'],
    "lite_holes2": _LITE_2X1 + ['style_hole=2'],
    "lite_bottom2": ['gridx=2', 'gridy=2', 'bottom_layer=2'],
    # Q32: every floor up to 0.3935 mm is the shrunken foot's bottom
    "lite_bottom0": _LITE_1X1X3 + ['bottom_layer=0'],
    "lite_bottom039": _LITE_1X1X3 + ['bottom_layer=0.39'],
    "lite_bottom04": _LITE_1X1X3 + ['bottom_layer=0.4'],
    "lite_bottom5": _LITE_1X1X3 + ['bottom_layer=5'],
    # Q31: the original keeps the lip, so in units this is lite_1x1x6_div1
    "lite_lip1_units": _LITE_1X1X6 + ['style_lip=1'],
    "lite_lip1_units_fixed": _LITE_1X1X6 + ['style_lip=1'],
    "lite_lip2_mode2": _LITE_LIP_MODE2 + ['style_lip=2'],
    "lite_lip1_mode2_fixed": _LITE_LIP_MODE2 + ['style_lip=1'],
    "lite_lip2_mode2_fixed": _LITE_LIP_MODE2 + ['style_lip=2'],
    "lite_lip0_patched": _LITE_2X1X3,
    "lite_short": ['gridx=2', 'gridy=1', 'gridz=2'],
    "lite_tab0": ['style_tab=0'],
    "lite_tab5": ['style_tab=5'],
    "lite_2x2x6_div1x1_tab3": ['gridx=2', 'gridy=2', 'divx=1', 'divy=1', 'style_tab=3'],
    "lite_6x1x6_div3x1_auto": ['gridx=6', 'gridy=1', 'divx=3', 'divy=1'],
    "lite_corners": ['style_hole=2', 'only_corners=true'],
    # Q22: only_corners cuts magnet holes even with style_hole = 0
    "lite_corners_style0": ['gridx=2', 'gridy=2', 'style_hole=0', 'only_corners=true'],
    "lite_half_0_5": ['gridx=0.5', 'gridy=1', 'gridz=3', 'divx=1', 'divy=1'],
    "lite_0_5x0_5x2_div2x2": ['gridx=0.5', 'gridy=0.5', 'gridz=2', 'divx=2', 'divy=2'],
    "lite_divbase2_holes1": _LITE_1X1X3 + ['div_base_x=2', 'div_base_y=2', 'style_hole=1'],
    "lite_1x1x6_div4x4_full": ['gridx=1', 'gridy=1', 'divx=4', 'divy=4', 'style_tab=0'],
    # Q28: over the page's cap of 4 per cell, closed pockets
    "lite_1x1x6_div5x5": ['gridx=1', 'gridy=1', 'divx=5', 'divy=5'],
    "lite_mm1_snap": _LITE_2X1 + ['gridz_define=1', 'gridz=20', 'enable_zsnap=true'],
    # Q8: no compartments, the plain solid bin
    "lite_divx0": ['gridx=1', 'gridy=1', 'gridz=3', 'divx=0', 'divy=1'],
    # Q33: compartments under 19.9 mm deep in more than one row, whose tall cutters' tab pieces
    # lean into the dividers inside the hollow (the production tall cut is .cutters there): 9 mm,
    # 19.2 mm (2 per cell, just under), and 26.4 mm (1.5 per cell, over, so .prism)
    "lite_1x1x12_div4x4": ['gridx=1', 'gridy=1', 'gridz=12', 'divx=4', 'divy=4'],
    "lite_4x1x6_div1x4_tab3": ['gridx=4', 'gridy=1', 'divx=1', 'divy=4', 'style_tab=3'],
    "lite_1x1x6_div1x2": ['gridx=1', 'gridy=1', 'divx=1', 'divy=2'],
    "lite_2x2x6_div2x3": ['gridx=2', 'gridy=2', 'divx=2', 'divy=3'],
    # Q26, Q33: too short for tabs, but the tall bin's tab pieces still shape the hollow
    "lite_1_5x0_5x2_div1x2_tab0": ['gridx=1.5', 'gridy=0.5', 'gridz=2', 'divx=1', 'divy=2', 'style_tab=0'],
    "lite_1_5x0_5x2_div1x2_tab5": ['gridx=1.5', 'gridy=0.5', 'gridz=2', 'divx=1', 'divy=2', 'style_tab=5'],
    # Q4: holes on half cells: none with Auto, every hole with base division 1, the corners' with
    # Only corners
    "lite_1_5x1x3_holes3": ['gridx=1.5', 'gridy=1', 'gridz=3', 'divx=1', 'divy=1', 'style_hole=3'],
    "lite_1_5x1x3_holes0": ['gridx=1.5', 'gridy=1', 'gridz=3', 'divx=1', 'divy=1', 'style_hole=0'],
    "lite_1_5x1x3_holes3_corners": ['gridx=1.5', 'gridy=1', 'gridz=3', 'divx=1', 'divy=1', 'style_hole=3', 'only_corners=true'],
    "lite_1_5x1x3_holes3_div1": ['gridx=1.5', 'gridy=1', 'gridz=3', 'divx=1', 'divy=1', 'style_hole=3', 'div_base_x=1'],
    # Snap in units with the lip removed and the height kept: the height is 7 * gridz + h_lip, so
    # snap rounds it up
    "lite_lip2_units_fixed": _LITE_1X1X6 + ['style_lip=2'],
    "lite_lip2_units_snap_fixed": _LITE_1X1X6 + ['style_lip=2', 'enable_zsnap=true'],
}
CASES.update(LITE_CASES)

# Lite cases run on the patched copy written by lite_lipfix_scad() instead of the lite file (Q31).
LITE_LIPFIX_CASES = {
    "lite_lip1_units_fixed", "lite_lip1_mode2_fixed", "lite_lip2_mode2_fixed", "lite_lip0_patched",
    "lite_lip2_units_fixed", "lite_lip2_units_snap_fixed",
}

# Lite cases run on the piece wrapper written by lite_defs_scad(); each sets `case`.
LITE_PIECE_CASES = set()

# The piece cases' configuration, also the whole-file case lite_holes3.
_LITE_PIECES = ['gridx=2', 'gridy=1', 'divx=2', 'divy=1', 'style_hole=3']
for _name, _defines in {
    "lite_piece_core": _LITE_PIECES + ['case="core"'],
    "lite_piece_core_corners": ['gridx=2', 'gridy=2', 'style_hole=2', 'only_corners=true', 'case="core"'],
    "lite_piece_core_div2": [
        'gridx=1', 'gridy=1', 'gridz=3', 'divx=1', 'divy=1', 'div_base_x=2', 'div_base_y=2',
        'style_hole=1', 'bottom_layer=0.4', 'case="core"',
    ],
    "lite_piece_hollow_a": _LITE_PIECES + ['case="hollow_a"'],
    "lite_piece_hollow_b": _LITE_PIECES + ['case="hollow_b"'],
    "lite_piece_part_a": _LITE_PIECES + ['case="part_a"'],
    "lite_piece_part_b": _LITE_PIECES + ['case="part_b"'],
    "lite_piece_whole": _LITE_PIECES + ['case="whole"'],
}.items():
    CASES[_name] = _defines
    LITE_PIECE_CASES.add(_name)
LITE_CASES["lite_holes3"] = _LITE_PIECES
CASES["lite_holes3"] = _LITE_PIECES

# The tall bin's cutters cut to z = -1...11.25 (Q33), for the prism tall cut.
for _name, _defines in {
    "lite_piece_tall_section": _LITE_PIECES + ['case="tall_section"'],
    "lite_piece_tall_section_partial": ['gridx=2', 'gridy=2', 'divx=1', 'divy=1', 'style_tab=3', 'case="tall_section"'],
    # The page's sphere count, odd, so the shadow is not symmetric (a later -D overrides $fn=64)
    "lite_piece_tall_section_fn45": ['gridx=1', 'gridy=1', 'divx=1', 'divy=1', 'case="tall_section"', '$fn=45'],
}.items():
    CASES[_name] = _defines
    LITE_PIECE_CASES.add(_name)

# gridfinity-rebuilt-lite.scad's top-level model call, removed by lite_defs_scad().
LITE_TOP_LEVEL = (
    'color("tomato")\n'
    'gridfinityLite(gridx, gridy, gridz, gridz_define, style_lip, enable_zsnap, l_grid, div_base_x, '
    'div_base_y, style_hole, only_corners) {\n'
    '    cutEqual(n_divx = divx, n_divy = divy, style_tab = style_tab, scoop_weight = 0);\n'
    '}\n'
)

# The pieces of gridfinityLite as modules. Each body is copied from lines 65 to 136 of the lite
# file; lite_defs_scad() checks that every copied expression occurs in the source as often as
# LITE_COPIED says, so a change to the source cannot go unnoticed. `length` is gridfinityLite's
# parameter, which the file's call sets to l_grid.
LITE_SELECTOR = """
case = "";
length = l_grid;
module lite_children() { cutEqual(n_divx = divx, n_divy = divy, style_tab = style_tab, scoop_weight = 0); }
module lite_bin() { gridfinityInit(gridx, gridy, height(gridz, gridz_define, style_lip, enable_zsnap), 0, length) lite_children(); }
module lite_core() {
    intersection() {
        difference() {
            gridfinityBase(gridx, gridy, length, div_base_x, div_base_y, style_hole, -d_wall*2, false, only_corners=only_corners);
            translate([-gridx*length/2,-gridy*length/2,2*h_base])
            cube([gridx*length,gridy*length,1000]);
        }
        translate([0,0,-1])
        rounded_rectangle(gridx*length-0.5005-d_wall*2, gridy*length-0.5005-d_wall*2, 1000, r_f2);
        translate([0,0,bottom_layer])
        rounded_rectangle(gridx*1000, gridy*1000, 1000, r_f2);
    }
}
module lite_slab() { translate([0,0,h_base+d_clear]) rounded_rectangle(gridx*length-0.5005-d_wall*2, gridy*length-0.5005-d_wall*2, h_base, r_f2); }
module lite_tall() { translate([0,0,-4*h_base]) gridfinityInit(gridx, gridy, height(20,0), 0, length) lite_children(); }
// The tall bin's cutters alone, with the special variables gridfinityInit sets for its children.
module lite_tall_cuts() { translate([0,0,-4*h_base]) { $gxx = gridx; $gyy = gridy; $dh = height(20,0); $dh0 = 0; $style_lip = 0; lite_children(); } }
module lite_hollow_a() { difference() { union() { lite_core(); lite_slab(); } lite_tall(); } }
module lite_hollow_b() { difference() { lite_core(); lite_tall(); } }
module lite_part_a() {
    difference() {
        union() { lite_bin(); gridfinityBase(gridx, gridy, length, div_base_x, div_base_y, style_hole, only_corners=only_corners); }
        lite_hollow_a();
    }
}
module lite_part_b() {
    difference() {
        translate([0,0,-1.6]) difference() {
            difference() { lite_bin(); lite_hollow_b(); }
            translate([0,0,9]) rounded_rectangle(gridx*1000, gridy*1000, gridz*1000, gridz);
        }
        rounded_rectangle(gridx*1000, gridy*1000, 5, r_f2);
    }
}
if (case == "core") lite_core();
if (case == "slab") lite_slab();
if (case == "hollow_a") lite_hollow_a();
if (case == "hollow_b") lite_hollow_b();
if (case == "part_a") lite_part_a();
if (case == "part_b") lite_part_b();
if (case == "whole") union() { lite_part_a(); lite_part_b(); }
if (case == "tall_section") intersection() { lite_tall_cuts(); translate([-1000, -1000, -1]) cube([2000, 2000, 12.25]); }
"""

# Expressions LITE_SELECTOR copies from the lite source, with how often each occurs there.
LITE_COPIED = {
    "gridfinityBase(gridx, gridy, length, div_base_x, div_base_y, style_hole, -d_wall*2, false, only_corners=only_corners);": 2,
    "translate([-gridx*length/2,-gridy*length/2,2*h_base]) cube([gridx*length,gridy*length,1000]);": 2,
    "translate([0,0,-1]) rounded_rectangle(gridx*length-0.5005-d_wall*2, gridy*length-0.5005-d_wall*2, 1000, r_f2);": 2,
    "translate([0,0,bottom_layer]) rounded_rectangle(gridx*1000, gridy*1000, 1000, r_f2);": 2,
    "translate([0,0,h_base+d_clear]) rounded_rectangle(gridx*length-0.5005-d_wall*2, gridy*length-0.5005-d_wall*2, h_base, r_f2);": 1,
    "translate([0,0,-4*h_base]) gridfinityInit(gridx, gridy, height(20,0), 0, length)": 2,
    "gridfinityInit(gridx, gridy, height(gridz, gridz_define, style_lip, enable_zsnap), 0, length)": 2,
    "gridfinityBase(gridx, gridy, length, div_base_x, div_base_y, style_hole, only_corners=only_corners);": 1,
    "translate([0,0,-1.6])": 1,
    "translate([0,0,9]) rounded_rectangle(gridx*1000, gridy*1000, gridz*1000, gridz);": 1,
    "rounded_rectangle(gridx*1000, gridy*1000, 5, r_f2);": 1,
}

# Cases run through the definitions-only wrapper (defs_scad()) instead of the baseplate file.
DEFS_CASES = {
    "cutter_weight", "cutter_skeleton", "cutter_countersink", "cutter_counterbore",
    "cutter_screws_2x3_n2", "cutter_holes_pattern",
}

# The case selector appended to the wrapper; `case` is set with -D.
CASE_SELECTOR = """
case = "";
if (case == "cutter_weight") cutter_weight();
if (case == "cutter_skeleton") linear_extrude(5) profile_skeleton();
if (case == "cutter_countersink") cutter_countersink();
if (case == "cutter_counterbore") cutter_counterbore();
if (case == "cutter_screws_2x3_n2") cutter_screw_together(2, 3, 6.4);
if (case == "cutter_holes_pattern") hole_pattern() { block_base_hole(1); }
"""

# Cases whose STL keeps OpenSCAD's double-precision coordinates (no float32 rounding), for cases
# where the rounding makes Manifold's import drop material instead of repairing slivers, or where
# the rounding alone brings the symmetric difference near its 0.05 mm^3 limit. lite_6x1x6_div3x1_auto
# (the longest lite case) measures 0.0457 mm^3 against the float32 STL and 8.5e-5 against the
# unrounded one, which Manifold imports without dropping material.
FULL_PRECISION = {"lite_6x1x6_div3x1_auto"}


def replace_once(text, old, new):
    if text.count(old) != 1:
        raise SystemExit(f"generate.py: expected exactly one occurrence of {old!r}, found {text.count(old)}")
    return text.replace(old, new)


def replace_count(text, old, new, count):
    if text.count(old) != count:
        raise SystemExit(f"generate.py: expected {count} occurrences of {old!r}, found {text.count(old)}")
    return text.replace(old, new)


def lite_lipfix_scad():
    """Writes Reference/generated/lite-lipfix.scad and returns its path.

    The lite source with `style_lip` passed to the two gridfinityInit calls of the bin itself
    (Q31: the original passes only `length`, so the wall and the cutters always keep the stacking
    lip). The tall bin of the hollow, at height(20, 0), keeps the regular lip.
    """
    text = LITE_SCAD.read_text()
    text = replace_count(
        text,
        "height(gridz, gridz_define, style_lip, enable_zsnap), 0, length)",
        "height(gridz, gridz_define, style_lip, enable_zsnap), 0, length, style_lip)",
        2,
    )
    lib = "gridfinity-rebuilt-utility.scad"
    text = replace_once(text, f"include <{lib}>", f"include <{LITE_SCAD.parent / lib}>")
    GENERATED_DIR.mkdir(exist_ok=True)
    out = GENERATED_DIR / "lite-lipfix.scad"
    out.write_text(text)
    return out


def lite_defs_scad():
    """Writes Reference/generated/lite-defs.scad and returns its path.

    The lite source without its top-level model call, its include made absolute, and
    LITE_SELECTOR appended, so the pieces of gridfinityLite can be rendered alone.
    """
    text = LITE_SCAD.read_text()
    flat = " ".join(text.split())
    for snippet, count in LITE_COPIED.items():
        found = flat.count(" ".join(snippet.split()))
        if found != count:
            raise SystemExit(f"generate.py: lite source has {found} copies of {snippet!r}, expected {count}")
    text = replace_once(text, LITE_TOP_LEVEL, "")
    lib = "gridfinity-rebuilt-utility.scad"
    text = replace_once(text, f"include <{lib}>", f"include <{LITE_SCAD.parent / lib}>")
    GENERATED_DIR.mkdir(exist_ok=True)
    out = GENERATED_DIR / "lite-defs.scad"
    out.write_text(text + LITE_SELECTOR)
    return out


def defs_scad():
    """Writes Reference/generated/baseplate-defs.scad and returns its path.

    The baseplate source without its top-level model call, so its modules can be called alone.
    """
    text = SCAD.read_text()
    text = replace_once(
        text,
        "color(\"tomato\")\ngridfinityBaseplate(gridx, gridy, l_grid, distancex, distancey, "
        "style_plate, enable_magnet, style_hole, fitx, fity);\n",
        "",
    )
    for lib in ("gridfinity-rebuilt-utility.scad", "standard.scad"):
        text = replace_once(text, f"include <{lib}>", f"include <{SCAD.parent / lib}>")
    GENERATED_DIR.mkdir(exist_ok=True)
    out = GENERATED_DIR / "baseplate-defs.scad"
    out.write_text(text + CASE_SELECTOR)
    return out


def lipfix_scad():
    """Writes Reference/generated/bins-lipfix.scad and returns its path.

    The bins source with `l_grid, style_lip` passed to gridfinityInit (Q21: the original never
    passes the lip style, so the wall and the cutters always keep the stacking lip).
    """
    text = BINS_SCAD.read_text()
    text = replace_once(text, "height_internal) {", "height_internal, l_grid, style_lip) {")
    lib = "gridfinity-rebuilt-utility.scad"
    text = replace_once(text, f"include <{lib}>", f"include <{BINS_SCAD.parent / lib}>")
    GENERATED_DIR.mkdir(exist_ok=True)
    out = GENERATED_DIR / "bins-lipfix.scad"
    out.write_text(text)
    return out


def vase_text(text):
    """The vase source with its include made absolute, so a copy in Reference/generated works."""
    return replace_once(text, VASE_INCLUDE, f"include <{VASE_SCAD.parent / 'gridfinity-rebuilt-utility.scad'}>")


def vase_defs_scad():
    """Writes Reference/generated/vase-defs.scad and returns its path."""
    text = vase_text(replace_once(VASE_SCAD.read_text(), VASE_TOP_LEVEL, ""))
    GENERATED_DIR.mkdir(exist_ok=True)
    out = GENERATED_DIR / "vase-defs.scad"
    out.write_text(text + VASE_SELECTOR)
    return out


def vase_patched_scad():
    """Writes Reference/generated/vase-patched.scad (the tab gate of QV1) and returns its path."""
    text = vase_text(replace_once(VASE_SCAD.read_text(), VASE_GATE, VASE_GATE_PATCHED))
    GENERATED_DIR.mkdir(exist_ok=True)
    out = GENERATED_DIR / "vase-patched.scad"
    out.write_text(text)
    return out


def calibration_scad(name):
    GENERATED_DIR.mkdir(exist_ok=True)
    out = GENERATED_DIR / f"{name}.scad"
    out.write_text(CALIBRATION_CASES[name])
    return out


def is_vase(name):
    return name in VASE_CASES or name in VASE_DEFS_CASES or name in VASE_PATCHED


def case_source(name):
    """The scad file and the -D defines of a case."""
    if name in VASE_CASES:
        return VASE_SCAD, VASE_CASES[name]
    if name in VASE_DEFS_CASES:
        selector, defines = VASE_DEFS_CASES[name]
        return vase_defs_scad(), [f'case="{selector}"', *defines]
    if name in VASE_PATCHED:
        return vase_patched_scad(), VASE_PATCHED[name]
    if name in CALIBRATION_CASES:
        return calibration_scad(name), []
    if name in DEFS_CASES:
        return defs_scad(), CASES[name]
    if name in LIPFIX_CASES:
        return lipfix_scad(), CASES[name]
    if name in LITE_LIPFIX_CASES:
        return lite_lipfix_scad(), CASES[name]
    if name in LITE_PIECE_CASES:
        return lite_defs_scad(), CASES[name]
    if name.startswith("lite_"):
        return LITE_SCAD, CASES[name]
    if name in BIN_CASES:
        return BINS_SCAD, CASES[name]
    return SCAD, CASES[name]


def all_cases():
    return [*CASES, *VASE_CASES, *VASE_DEFS_CASES, *VASE_PATCHED, *CALIBRATION_CASES]


def parse_ascii_stl(path):
    verts = []
    for line in path.read_text().splitlines():
        m = re.match(r"\s*vertex\s+(\S+)\s+(\S+)\s+(\S+)", line)
        if m:
            verts.append(tuple(float(g) for g in m.groups()))
    volume = 0.0
    for i in range(0, len(verts), 3):
        a, b, c = verts[i:i + 3]
        volume += (
            a[0] * (b[1] * c[2] - b[2] * c[1])
            - a[1] * (b[0] * c[2] - b[2] * c[0])
            + a[2] * (b[0] * c[1] - b[1] * c[0])
        ) / 6.0
    mins = [min(v[k] for v in verts) for k in range(3)]
    maxs = [max(v[k] for v in verts) for k in range(3)]
    return {"volume": abs(volume), "min": mins, "max": maxs}


def read_triangles(path):
    """The triangles of an ASCII STL, each a tuple of three (x, y, z) vertices in file order."""
    verts = []
    for line in path.read_text().splitlines():
        m = re.match(r"\s*vertex\s+(\S+)\s+(\S+)\s+(\S+)", line)
        if m:
            verts.append(tuple(float(g) for g in m.groups()))
    return [tuple(verts[i:i + 3]) for i in range(0, len(verts), 3)]


def section(triangles, z, probes=()):
    """The cross-section of a closed mesh with the plane at height z.

    Each triangle that crosses the plane gives one segment, oriented with the solid on its
    left: along z x n, where n is the triangle's outward normal (STL triangles run
    counterclockwise seen from outside). The area is the shoelace sum over the segments, which
    needs no chaining. Segment ends are keyed by the mesh edge they lie on, so the two triangles
    of an edge share an end exactly, and the loops are the connected groups of ends. A probe
    (axis, at, from, to) is the line along x at y = at ("x") or along y at x = at ("y"),
    clipped to [from, to]; its length is the part inside the section, from the sorted
    crossings of the line with the segments.
    """
    segments = []
    for tri in triangles:
        if any(abs(v[2] - z) < 1e-9 for v in tri):
            raise SystemExit(f"generate.py: a vertex lies on the plane z = {z}; choose another height")
        ends = []
        for i in range(3):
            a, b = tri[i], tri[(i + 1) % 3]
            if (a[2] < z) != (b[2] < z):
                lo, hi = (a, b) if a < b else (b, a)
                t = (z - lo[2]) / (hi[2] - lo[2])
                ends.append(((lo, hi), (lo[0] + t * (hi[0] - lo[0]), lo[1] + t * (hi[1] - lo[1]))))
        if len(ends) != 2:
            continue
        a, b, c = tri
        ux, uy, uz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
        vx, vy, vz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
        nx, ny = uy * vz - uz * vy, uz * vx - ux * vz
        (ka, pa), (kb, pb) = ends
        if (pb[0] - pa[0]) * -ny + (pb[1] - pa[1]) * nx < 0:
            (ka, pa), (kb, pb) = (kb, pb), (ka, pa)
        segments.append((ka, pa, kb, pb))

    area = sum(pa[0] * pb[1] - pb[0] * pa[1] for _, pa, _, pb in segments) / 2

    parent = {}

    def find(k):
        parent.setdefault(k, k)
        while parent[k] != k:
            parent[k] = parent[parent[k]]
            k = parent[k]
        return k

    for ka, _, kb, _ in segments:
        parent[find(ka)] = find(kb)
    loops = len({find(k) for k in list(parent)})

    measured = []
    for axis, at, start, end in probes:
        u, w = (0, 1) if axis == "x" else (1, 0)   # u runs along the probe, w across it
        crossings = sorted(
            pa[u] + (at - pa[w]) * (pb[u] - pa[u]) / (pb[w] - pa[w])
            for _, pa, _, pb in segments
            if (pa[w] < at) != (pb[w] < at)
        )
        if len(crossings) % 2:
            raise SystemExit(f"generate.py: probe {axis} = {at} at z = {z} crosses an odd number of times")
        length = sum(max(0.0, min(hi, end) - max(lo, start)) for lo, hi in zip(crossings[0::2], crossings[1::2]))
        measured.append({"axis": axis, "at": at, "from": start, "to": end, "length": length})
    return {"z": z, "area": area, "loops": loops, "probes": measured}


def round_stl_to_float32(path):
    """Rewrites an ASCII STL in place with every vertex coordinate rounded to float32."""
    def f32(text):
        return repr(struct.unpack("<f", struct.pack("<f", float(text)))[0])

    lines = []
    for line in path.read_text().splitlines():
        m = re.match(r"(\s*vertex\s+)(\S+)\s+(\S+)\s+(\S+)", line)
        lines.append(m.group(1) + " ".join(f32(g) for g in m.groups()[1:]) if m else line)
    path.write_text("\n".join(lines) + "\n")


def run_case(name, scad=None, stl=None):
    source, case_defines = case_source(name)
    scad = scad or source
    defines = [arg for d in case_defines for arg in ("-D", d)]
    STL_DIR.mkdir(exist_ok=True)
    stl = stl or STL_DIR / f"{name}.stl"
    start = time.monotonic()
    try:
        subprocess.run(
            [OPENSCAD, "-o", str(stl), "--export-format", "asciistl",
             "-D", f"$fn={FN}", *defines, str(scad)],
            check=True, capture_output=True, text=True,
        )
    except subprocess.CalledProcessError as e:
        print(f"OpenSCAD stderr for case {name}:\n{e.stderr}", file=sys.stderr)
        print(f"OpenSCAD stdout for case {name}:\n{e.stdout}", file=sys.stderr)
        raise SystemExit(
            f"generate.py: case {name!r} failed (OpenSCAD exit {e.returncode})"
        )
    print(f"{name}: OpenSCAD took {time.monotonic() - start:.1f}s", file=sys.stderr)
    metrics = parse_ascii_stl(stl)
    if is_vase(name):
        # The Swift tests build their configuration from these (VaseTestSupport.swift).
        metrics["defines"] = list(case_defines)
    if name in SECTIONS:
        # Sliced from the full-precision STL, before the float32 rounding below.
        triangles = read_triangles(stl)
        metrics["sections"] = [section(triangles, z, probes) for z, probes in SECTIONS[name]]
    if name not in FULL_PRECISION:
        round_stl_to_float32(stl)
    return metrics


def run_derived(name):
    """Runs the selector "derived" and returns the echoed values with the case's defines."""
    import tempfile
    defines = ['case="derived"', *DERIVED_CASES[name]]
    with tempfile.TemporaryDirectory() as tmp:
        result = subprocess.run(
            [OPENSCAD, "-o", str(Path(tmp) / "d.stl"), "--export-format", "asciistl",
             *[arg for d in defines for arg in ("-D", d)], str(vase_defs_scad())],
            check=True, capture_output=True, text=True,
        )
    m = re.search(r"ECHO: derived = \[(.*?)\]", result.stderr)
    if not m:
        raise SystemExit(f"generate.py: no derived echo for {name}:\n{result.stderr}")
    values = [float(v) for v in m.group(1).split(",")]
    return {"defines": DERIVED_CASES[name], **dict(zip(DERIVED_FIELDS, values))}


def box_triangles(x0, y0, z0, x1, y1, z1):
    """The 12 triangles of an axis-aligned box, counterclockwise seen from outside."""
    quads = [
        [(x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0)],  # bottom, -z
        [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],  # top, +z
        [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)],  # front, -y
        [(x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0)],  # back, +y
        [(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)],  # left, -x
        [(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)],  # right, +x
    ]
    return [t for q in quads for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3]))]


def self_test():
    """Checks section() on the calibration tube against hand-computed values, and on two unit
    cubes 0.001 apart, which must stay two loops (a slab cut through by a magic slice)."""
    s = run_case("calib_tube_slit")["sections"]
    lengths = [[round(p["length"], 6) for p in x["probes"]] for x in s]
    assert abs(s[0]["area"] - 36) < 1e-6 and s[0]["loops"] == 2 and lengths[0] == [1.0, 1.0, 2.0], s[0]
    assert abs(s[1]["area"] - 35.999) < 1e-6 and s[1]["loops"] == 1 and lengths[1] == [0.0, 1.0, 1.999], s[1]
    pair = box_triangles(0, 0, 0, 1, 1, 1) + box_triangles(0, 1.001, 0, 1, 2.001, 1)
    p = section(pair, 0.5, [("y", 0.5, -1, 3)])
    assert abs(p["area"] - 2) < 1e-9 and p["loops"] == 2 and abs(p["probes"][0]["length"] - 2) < 1e-9, p
    print("section self-test passed")


def print_section(args):
    """--section STL Z [AXIS AT FROM TO]...: prints one section of any ASCII STL."""
    stl, z, rest = Path(args[0]), float(args[1]), args[2:]
    probes = [(rest[i], float(rest[i + 1]), float(rest[i + 2]), float(rest[i + 3])) for i in range(0, len(rest), 4)]
    print(json.dumps(section(read_triangles(stl), z, probes), indent=2))


def check_vase_patch():
    """Runs every whole-file vase case through the original and the patched file."""
    import tempfile
    patched = vase_patched_scad()
    with tempfile.TemporaryDirectory() as tmp:
        for name in VASE_CASES:
            a = run_case(name, VASE_SCAD, Path(tmp) / "a.stl")["volume"]
            b = run_case(name, patched, Path(tmp) / "b.stl")["volume"]
            status = "DIFFERS" if abs(a - b) > 1e-9 else "same"
            print(f"CHECK {name}: original {a:.6f} patched {b:.6f} {status}", flush=True)


def main():
    args = sys.argv[1:]
    if args == ["--self-test"]:
        return self_test()
    if args == ["--check-vase-patch"]:
        return check_vase_patch()
    if args[:1] == ["--section"]:
        return print_section(args[1:])
    names = args or [*all_cases(), *DERIVED_CASES]
    data = json.loads(OUT.read_text()) if OUT.exists() else {}
    derived = json.loads(DERIVED_OUT.read_text()) if DERIVED_OUT.exists() else {}
    for name in names:
        if name in DERIVED_CASES:
            derived[name] = run_derived(name)
            print(name, derived[name])
        else:
            data[name] = run_case(name)
            print(name, data[name])
    if any(n not in DERIVED_CASES for n in names):
        OUT.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")
    if any(n in DERIVED_CASES for n in names):
        DERIVED_OUT.write_text(json.dumps(derived, indent=2, sort_keys=True) + "\n")


if __name__ == "__main__":
    main()
