"""Runs OpenSCAD for each reference case and records volume and bounding box.

Usage: python3 -I Reference/generate.py [case ...]   (default: all cases)
"""
import json
import re
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCAD = HERE / "reference.scad"
OUT = HERE / "reference.json"
STL_DIR = HERE / "stl"
OPENSCAD = "/opt/homebrew/bin/openscad"
FN = 64  # keep equal to the segment count used by GridfinityTestSupport measure()

CASES = ["unit_cube", "profile_base", "profile_wall", "profile_wall2", "rounded_rectangle",
         "block_base_solid", "block_base_solid_offset",
         "block_wall_2x1", "block_wall_1x2", "block_wall_lipless_1x1", "block_bottom_2x1",
         "init_2x1x3", "init_2x1x3_lipless", "cut_move_marker", "cut_move_marker_dh0", "pattern_linear",
         "hole_style1", "hole_style2", "hole_style3", "hole_style2_off", "hole_refined",
         "base_1x1_style0", "base_2x1_style1", "base_2x2_style2", "base_1x1_style3", "base_1x1_style4",
         "base_2x2_corners", "base_2x2_baseplate", "base_1_5x1_half", "base_1x1_offset_neg",
         "spike_sphere", "spike_scoop", "spike_tab", "spike_cut3d", "spike_tab_raw",
         "profile_cutter_scoop", "profile_cutter_short", "profile_cutter_noscoop", "profile_cutter_half",
         "profile_tab", "profile_tab_lip", "transform_main_40",
         "transform_tab_left", "transform_tab_center", "transform_tab_right",
         "cutter_first_auto", "cutter_last_full", "cutter_interior_none", "cutter_none_lastrow",
         "cutter_partial_left", "cutter_partial_center", "cutter_partial_right", "cutter_auto_middle",
         "cutter_zsmall_noscoop", "cutter_lipless_noscoop", "cutter_scoop05",
         "cutter_narrow_left", "cutter_lipless_auto_wide",
         "cutter_front_row_partial", "cutter_back_row_partial", "cutter_interior_row_noscoop",
         "cutter_last_column_partial", "cutter_shallow", "cutter_full_79_scoop03", "cutter_small_interior",
         "init_cutequal_2x1x3", "init_cutequal_3x2x6_tab0", "init_cutequal_lipless", "init_cut_clamped",
         "init_cyl_x", "init_cyl_y", "init_cyl_z", "init_cyl_internal", "profile_wall_sub"]

# Cases that reuse a scad case with extra OpenSCAD defines. A later -D overrides the file's
# own assignment, and derived values such as d_magic (computed in standard.scad from d_wall)
# are evaluated with the overridden value. lid-bin.scad sets d_wall = 1.6.
# Maps case name -> (scad case name, extra defines).
VARIANTS = {
    "profile_wall_dw16": ("profile_wall", ["d_wall=1.6"]),
    "block_bottom_2x1_dw16": ("block_bottom_2x1", ["d_wall=1.6"]),
    "cut_move_marker_dw16": ("cut_move_marker", ["d_wall=1.6"]),
    "init_2x1x3_dw16": ("init_2x1x3", ["d_wall=1.6"]),
    # The scoop circle with 45 fragments, not a multiple of 4.
    "profile_cutter_fn45": ("profile_cutter_scoop", ["$fn=45"]),
    # The page's fillet sphere: 45 segments (r_f2 at $fa = 8, $fs = 0.25), odd, so 23 rings.
    "cutter_partial_left_fn45": ("cutter_partial_left", ["$fn=45"]),
    "profile_wall_inner12": ("profile_wall", ["d_wall=2.4"]),
    "profile_wall_sub_inner12": ("profile_wall_sub", ["d_wall=2.4"]),
}
CASES += list(VARIANTS)

# Cases run on Reference/generated/reference-raw.scad, whose utility file has fillet_cutter's
# minkowski() replaced by a plain union: the cutter pieces without fillets. `$only = t` keeps only
# the group of fillet_cutter(t) (default -1, all groups).
# Maps case name -> (scad case name, extra defines).
RAW = {
    "cutter_partial_left_raw": ("cutter_partial_left", []),
    "cutter_partial_center_raw": ("cutter_partial_center", []),
    "cutter_last_full_raw": ("cutter_last_full", []),
    "cutter_zsmall_noscoop_raw": ("cutter_zsmall_noscoop", []),
    # Group 0 alone, 249.6 mm deep: the only case where the +0.001 end-cut offsets (Q24) exceed
    # the tolerances.
    "cutter_deep_ends_raw_g0": ("cutter_deep_ends", ["$only=0"]),
}
# Groups 0 and 2 of a partial tab share the faces of the tab triangle exactly, so the unions of
# all groups have a zero-thickness crack there; the partial cases are also compared group by group.
for _case in ("cutter_partial_left", "cutter_partial_center"):
    for _t in range(4):
        RAW[f"{_case}_raw_g{_t}"] = (_case, [f"$only={_t}"])
CASES += list(RAW)

OSC = HERE.parent.parent.parent / "Lidded Bins" / "gridfinity-rebuilt-openscad"
GENERATED_DIR = HERE / "generated"
RAW_OLD = "    minkowski() {\n        children();\n        sphere(r = r_f2-t/1000);\n    }\n"
RAW_NEW = "    if ($only < 0 || $only == t) union() {\n        children();\n    }\n"


def replace_once(text, old, new):
    if text.count(old) != 1:
        raise SystemExit(f"generate.py: expected exactly one occurrence of {old!r}, found {text.count(old)}")
    return text.replace(old, new)


def raw_scad():
    """Writes Reference/generated/utility-raw.scad and reference-raw.scad; returns the latter's path.

    utility-raw.scad is the utility file with fillet_cutter's minkowski() replaced by a union of
    the group selected by `$only`; reference-raw.scad is reference.scad including it instead of
    the original, with `$only = -1` (every group).
    """
    utility = (OSC / "gridfinity-rebuilt-utility.scad").read_text()
    utility = replace_once(utility, RAW_OLD, RAW_NEW)
    utility = replace_once(utility, "include <standard.scad>", f"include <{OSC / 'standard.scad'}>")
    GENERATED_DIR.mkdir(exist_ok=True)
    raw_utility = GENERATED_DIR / "utility-raw.scad"
    raw_utility.write_text(utility)
    first, rest = SCAD.read_text().split("\n", 1)
    if not (first.startswith("include <") and first.endswith("gridfinity-rebuilt-utility.scad>")):
        raise SystemExit(f"generate.py: unexpected first line of reference.scad: {first!r}")
    out = GENERATED_DIR / "reference-raw.scad"
    out.write_text(f"include <{raw_utility}>\n$only = -1;\n" + rest)
    return out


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


def run_case(name):
    scad_case, extra = VARIANTS.get(name, (name, []))
    scad = SCAD
    if name in RAW:
        (scad_case, extra), scad = RAW[name], raw_scad()
    defines = [arg for d in extra for arg in ("-D", d)]
    STL_DIR.mkdir(exist_ok=True)
    stl = STL_DIR / f"{name}.stl"
    start = time.monotonic()
    try:
        subprocess.run(
            [OPENSCAD, "-o", str(stl), "--export-format", "asciistl",
             "-D", f'case="{scad_case}"', "-D", f"$fn={FN}", *defines, str(scad)],
            check=True, capture_output=True, text=True,
        )
    except subprocess.CalledProcessError as e:
        print(f"OpenSCAD stderr for case {name}:\n{e.stderr}", file=sys.stderr)
        print(f"OpenSCAD stdout for case {name}:\n{e.stdout}", file=sys.stderr)
        raise SystemExit(
            f"generate.py: case {name!r} failed (OpenSCAD exit {e.returncode})"
        )
    print(f"{name}: OpenSCAD took {time.monotonic() - start:.1f}s", file=sys.stderr)
    return parse_ascii_stl(stl)


def main():
    names = sys.argv[1:] or CASES
    data = json.loads(OUT.read_text()) if OUT.exists() else {}
    for name in names:
        data[name] = run_case(name)
        print(name, data[name])
    OUT.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")


if __name__ == "__main__":
    main()
