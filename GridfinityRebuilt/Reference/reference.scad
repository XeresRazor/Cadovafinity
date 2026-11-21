include <../../../Lidded Bins/gridfinity-rebuilt-openscad/gridfinity-rebuilt-utility.scad>

case = "unit_cube";

if (case == "unit_cube") {
    cube([2, 3, 4]);
}
else if (case == "profile_base") {
    linear_extrude(10) profile_base();
}
else if (case == "profile_wall") {
    $dh = 16;
    linear_extrude(10) profile_wall();
}
else if (case == "profile_wall2") {
    $dh = 16;
    linear_extrude(10) profile_wall2();
}
else if (case == "rounded_rectangle") {
    rounded_rectangle(40, 20, 7, 4);
}
else if (case == "block_base_solid") {
    block_base_solid(1, 1, l_grid, 0);
}
else if (case == "block_base_solid_offset") {
    block_base_solid(1, 1, l_grid, -1.5);
}
else if (case == "block_wall_2x1") {
    $dh = 16;
    block_wall(2, 1, l_grid) profile_wall();
}
else if (case == "block_wall_1x2") {
    $dh = 16;
    block_wall(1, 2, l_grid) profile_wall();
}
else if (case == "block_wall_lipless_1x1") {
    $dh = 16;
    block_wall(1, 1, l_grid) profile_wall2();
}
else if (case == "block_bottom_2x1") {
    block_bottom(15.9, 2, 1, l_grid);
}
else if (case == "init_2x1x3") {
    gridfinityInit(2, 1, 16, 0, l_grid, 0) {}
}
else if (case == "init_2x1x3_lipless") {
    gridfinityInit(2, 1, 16, 0, l_grid, 1) {}
}
else if (case == "cut_move_marker") {
    // A unit cube moved to the middle of compartment (1, 0, w=1, h=1) of a 3x2 bin.
    $gxx = 3; $gyy = 2; $dh = 16; $dh0 = 0;
    cut_move(1, 0, 1, 1) translate([-0.5, -0.5, 0]) cube(1);
}
else if (case == "cut_move_marker_dh0") {
    // Same marker with an internal height override, so the z offset uses $dh0.
    $gxx = 3; $gyy = 2; $dh = 16; $dh0 = 20;
    cut_move(1, 0, 1, 1) translate([-0.5, -0.5, 0]) cube(1);
}
else if (case == "pattern_linear") {
    pattern_linear(3, 2, 10, 7) translate([1, 2, 0]) cube([2, 3, 4]);
}
else if (case == "hole_style1") { block_base_hole(1, 0); }
else if (case == "hole_style2") { block_base_hole(2, 0); }
else if (case == "hole_style3") { block_base_hole(3, 0); }
else if (case == "hole_style2_off") { block_base_hole(2, -0.5); }
else if (case == "hole_refined") { refined_hole(); }
else if (case == "base_1x1_style0")        { gridfinityBase(1, 1, l_grid, 0, 0, 0, 0, true, false); }
else if (case == "base_2x1_style1")        { gridfinityBase(2, 1, l_grid, 0, 0, 1, 0, true, false); }
else if (case == "base_2x2_style2")        { gridfinityBase(2, 2, l_grid, 0, 0, 2, 0, true, false); }
else if (case == "base_1x1_style3")        { gridfinityBase(1, 1, l_grid, 0, 0, 3, 0, true, false); }
else if (case == "base_1x1_style4")        { gridfinityBase(1, 1, l_grid, 0, 0, 4, 0, true, false); }
else if (case == "base_2x2_corners")       { gridfinityBase(2, 2, l_grid, 0, 0, 2, 0, true, true); }
else if (case == "base_2x2_baseplate")     { gridfinityBase(2, 2, l_grid, 1, 1, 0, 0.5, false, false); }
else if (case == "base_1_5x1_half")        { gridfinityBase(1.5, 1, l_grid, 0, 0, 0, 0, true, false); }
else if (case == "base_1x1_offset_neg")    { gridfinityBase(1, 1, l_grid, 0, 0, 2, -1.2, true, false); }
else if (case == "spike_sphere") { sphere(r = r_f2); }
else if (case == "spike_scoop") {
    minkowski() {
        translate([0, 0, -7]) linear_extrude(14) spike_outline();
        sphere(r = r_f2);
    }
}
else if (case == "spike_tab") {
    minkowski() {
        translate([0, 0, -7]) linear_extrude(14) difference() {
            spike_outline();
            offset(delta = r_f2) polygon([[0, 34.8], [15.85, 34.8], [0, 34.8 - 15.85 * tan(36)]]);
        }
        sphere(r = r_f2);
    }
}
else if (case == "spike_cut3d") {
    minkowski() {
        difference() {
            translate([0, 0, -7]) linear_extrude(14) spike_outline();
            translate([10, 0, 7]) rotate([0, 90, 0]) translate([0, 0, -20]) linear_extrude(40)
                offset(delta = r_f2) polygon([[0, 34.8], [3.5, 34.8], [0, 31.3]]);
        }
        sphere(r = r_f2 - 1/1000);
    }
}
else if (case == "spike_tab_raw") {
    translate([0, 0, -7]) linear_extrude(14) difference() {
        spike_outline();
        offset(delta = r_f2) polygon([[0, 34.8], [15.85, 34.8], [0, 34.8 - 15.85 * tan(36)]]);
    }
}
else if (case == "profile_cutter_scoop")    { $dh = 37; linear_extrude(1) profile_cutter(34.8, 79.95, 1); }
else if (case == "profile_cutter_short")    { $dh = 37; linear_extrude(1) profile_cutter(34.8, 19.7, 1); }
else if (case == "profile_cutter_noscoop")  { $dh = 37; linear_extrude(1) profile_cutter(34.8, 40, 0); }
else if (case == "profile_cutter_half")     { $dh = 37; linear_extrude(1) profile_cutter(34.8, 40, 0.5); }
else if (case == "profile_tab")             { linear_extrude(1) profile_cutter_tab(34.8, d_tabh, a_tab); }
else if (case == "profile_tab_lip")         { linear_extrude(1) profile_cutter_tab(34.8, d_wall2-d_wall+1.2, 45); }
else if (case == "transform_main_40")       { transform_main(40) square([10, 5]); }
else if (case == "transform_tab_left")      { transform_tab(-1, 81.6, d_wall2-d_wall-d_clear) square([10, 5]); }
else if (case == "transform_tab_center")    { transform_tab(0, 81.6, 0) square([10, 5]); }
else if (case == "transform_tab_right")     { transform_tab(1, 81.6, 0) square([10, 5]); }
else if (case == "cutter_first_auto")      { $gxx = 2; $gyy = 1; $dh = 16; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 1, 1, 1, 1); }
else if (case == "cutter_last_full")       { $gxx = 3; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(2, 1, 1, 1, 0, 1); }
else if (case == "cutter_interior_none")   { $gxx = 3; $gyy = 3; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(1, 1, 1, 1, 5, 1); }
else if (case == "cutter_none_lastrow")    { $gxx = 1; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 1, 1, 1, 5, 1); }
else if (case == "cutter_partial_left")    { $gxx = 2; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 2, 2, 2, 1); }
else if (case == "cutter_partial_center")  { $gxx = 2; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 2, 2, 3, 1); }
else if (case == "cutter_partial_right")   { $gxx = 2; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 2, 2, 4, 1); }
else if (case == "cutter_auto_middle")     { $gxx = 6; $gyy = 1; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(2, 0, 2, 1, 1, 1); }
else if (case == "cutter_zsmall_noscoop")  { $gxx = 2; $gyy = 2; $dh = 9;  $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 1, 1, 1, 0); }
else if (case == "cutter_lipless_noscoop") { $gxx = 2; $gyy = 1; $dh = 16; $dh0 = 0; $style_lip = 1; block_cutter(0, 0, 1, 1, 1, 0); }
else if (case == "cutter_scoop05")         { $gxx = 1; $gyy = 1; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 1, 1, 1, 0.5); }
else if (case == "cutter_narrow_left")     { $gxx = 5; $gyy = 1; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(1.25, 0, 1.25, 1, 2, 1); }
else if (case == "cutter_lipless_auto_wide") { $gxx = 2; $gyy = 1; $dh = 16; $dh0 = 0; $style_lip = 1; block_cutter(0, 0, 2, 1, 1, 1); }
// Branches the cases above do not reach: a partial tab in a front row alone (ycutlast false) and in a
// back row alone (ycutfirst false), an interior row with a partial tab and no scoop, a partial tab
// with only xcutlast, compartments shallower than the profile (negative lengths in group 1), a full
// tab with scoop 0.3 at 79 mm, a small interior compartment, and one cell 6 cells deep, where the
// +0.001 offsets of fillet_cutter(0)'s lip end cuts exceed the tolerances (Q24)
else if (case == "cutter_front_row_partial")  { $gxx = 2; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 2, 1, 2, 1); }
else if (case == "cutter_back_row_partial")   { $gxx = 2; $gyy = 2; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 1, 2, 1, 4, 1); }
else if (case == "cutter_interior_row_noscoop") { $gxx = 4; $gyy = 3; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 1, 2, 1, 3, 0); }
else if (case == "cutter_last_column_partial") { $gxx = 4; $gyy = 1; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(2, 0, 2, 1, 2, 1); }
else if (case == "cutter_shallow")            { $gxx = 1; $gyy = 1; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 1, 0.25, 1, 1); }
else if (case == "cutter_full_79_scoop03")    { $gxx = 3; $gyy = 2; $dh = 79; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 3, 0.25, 0, 0.3); }
else if (case == "cutter_small_interior")     { $gxx = 1; $gyy = 1; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0.75, 0.75, 0.25, 0.25, 1, 1); }
else if (case == "cutter_deep_ends")          { $gxx = 1; $gyy = 6; $dh = 37; $dh0 = 0; $style_lip = 0; block_cutter(0, 0, 1, 6, 5, 1); }
else if (case == "init_cutequal_2x1x3")      { gridfinityInit(2, 1, height(3), 0) cutEqual(2, 1, 1, 1); }
else if (case == "init_cutequal_3x2x6_tab0") { gridfinityInit(3, 2, height(6), 0) cutEqual(3, 2, 0, 0); }
else if (case == "init_cutequal_lipless")    { gridfinityInit(2, 1, height(3), 0, l_grid, 1) cutEqual(2, 1, 1, 1); }
else if (case == "init_cut_clamped")         { gridfinityInit(2, 1, height(3), 0) cut(-0.5, 0, 5, 1, 5, 1); }
else if (case == "init_cyl_x")               { gridfinityInit(2, 1, height(6), 0) cutCylinders(2, 1, 12, 10, 1, 0); }
else if (case == "init_cyl_y")               { gridfinityInit(1, 2, height(6), 0) cutCylinders(1, 3, 8, 15, 2, 1); }
else if (case == "init_cyl_z")               { gridfinityInit(2, 2, height(6), 0) cutCylinders(3, 2, 10, 5, 2, 2); }
else if (case == "init_cyl_internal")        { gridfinityInit(2, 2, height(6), 12) cutCylinders(2, 2, 10, 3, 1, 2); }
else if (case == "profile_wall_sub") {
    $dh = 16;
    linear_extrude(10) profile_wall_sub();
}
// CASES: later tasks append `else if (case == "...") { ... }` blocks above this line.

// The outline used by the fillet spike: like profile_cutter, three small squares and a scoop arc.
module spike_outline() {
    hull() {
        translate([2.8, 2.8]) square(0.1);
        translate([2.8, 33.4]) square(0.1);
        translate([14, 33.4]) square(0.1);
        translate([6, 12.5]) intersection() { circle(9.7); mirror([0, 1]) square(19.4); }
    }
}
