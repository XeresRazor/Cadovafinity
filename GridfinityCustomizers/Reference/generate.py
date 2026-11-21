"""Runs OpenSCAD on gridfinity-rebuilt-baseplate.scad and gridfinity-rebuilt-bins.scad for each reference case and records volume and bounding box.

The baseplate file and the bins file run their model at include time, so they are run directly
with -D overrides.
Cases in DEFS_CASES test the cutter modules on their own. They run a wrapper written to
Reference/generated/baseplate-defs.scad at run time (the original is never edited): the baseplate
source with its top-level gridfinityBaseplate call removed, its includes made absolute, and a
`case` selector appended; see defs_scad().
Cases in LIPFIX_CASES run a patched copy of the bins file, Reference/generated/bins-lipfix.scad,
that passes the lip style to gridfinityInit; see lipfix_scad().

Volume and bounds are measured on OpenSCAD's full-precision ASCII STL. The STL kept in
Reference/stl/ for the symmetric-difference check then has every coordinate rounded to float32,
which is what a binary STL stores. OpenSCAD's double-precision output mixes float32-rounded and
exact vertices on shared planes, which leaves sliver triangles about 1e-10 mm thick. When Cadova
imports such a mesh, Manifold's topology cleanup can collapse vertices next to those slivers and
change the solid. With float32 coordinates the slivers collapse to exact duplicates and the import
keeps the solid. Cases in FULL_PRECISION keep the unrounded file instead.

The script also runs gridfinity-spiral-vase.scad directly with -D overrides (VASE_CASES) and
through a definitions wrapper that removes its top-level model call (VASE_DEFS_CASES).

Usage: python3 -I Reference/generate.py [case ...]   (default: all cases)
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
"""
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
# where the rounding makes Manifold's import drop material instead of repairing slivers.
FULL_PRECISION = set()


def replace_once(text, old, new):
    if text.count(old) != 1:
        raise SystemExit(f"generate.py: expected exactly one occurrence of {old!r}, found {text.count(old)}")
    return text.replace(old, new)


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
    if name not in FULL_PRECISION:
        round_stl_to_float32(stl)
    return metrics


def main():
    names = sys.argv[1:] or all_cases()
    data = json.loads(OUT.read_text()) if OUT.exists() else {}
    for name in names:
        data[name] = run_case(name)
        print(name, data[name])
    OUT.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")


if __name__ == "__main__":
    main()
