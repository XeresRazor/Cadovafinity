import Foundation
import Cadova
import GridfinityModels

// The lite bin customizer's project. Built natively (`swift run gridfinity-lite`), every parameter
// has its default value, so this writes `Models/Lite bin.3mf` for the default lite bin.
//
// The page lists a parameter only when the build reads it, in the order the reads happen. The
// parameters are declared in the project body, where a declaration alone lists nothing, and read
// only when they matter:
// - the height control of the chosen height style (declared inside its case, so only the active
//   one is listed);
// - Snap to 7 mm, after the lip style, for the two millimeter styles and, in 7 mm units, with the
//   lip removed and the height kept, whose height (7 * gridz + h_lip) snap rounds up
//   (`LiteDesign.snapChangesHeight`);
// - Tab style only when it changes the part (`LiteDesign.tabStyleChangesPart`): the bin is tall
//   enough to have tabs (Q26), or its compartments are shallow enough for the tall bin's tab
//   pieces to reach into the hollow;
// - Only corners only for the hole styles that have holes (Q22), on any bin but 1 x 1, whose
//   corner holes are its foot's (`LiteDesign.onlyCornersChangesPart`);
// - Base division X (Y) only on a grid size that ends in a half cell, where Auto and 1 differ
//   (`LiteDesign.baseDivisionXChangesPart`).
//
// Every default comes from `LiteInput.defaults`, and every range from `LiteLimits`.

let defaults = LiteInput.defaults

/// A length in mm as the page shows it: up to two decimals, without trailing zeros.
func millimeters(_ value: Double) -> String {
    var text = String(format: "%.2f", value)
    while text.hasSuffix("0") { text.removeLast() }
    if text.hasSuffix(".") { text.removeLast() }
    return text
}

/// A number of grid cells as the page shows it: 1.5 prints "1.5", 3 prints "3".
func cells(_ value: Double) -> String { millimeters(value) }

await Project(packageRelative: "Models") {
    @Parameter("Grid width", in: LiteLimits.gridSize, step: LiteLimits.gridStep, unit: "cells",
               description: "Bin width in 42 mm Gridfinity cells, in steps of half a cell (gridx). A larger bin has more feet to hollow and takes longer to build.")
    var gridX = defaults.gridX

    @Parameter("Grid depth", in: LiteLimits.gridSize, step: LiteLimits.gridStep, unit: "cells",
               description: "Bin depth in 42 mm Gridfinity cells, in steps of half a cell (gridy). A larger bin has more feet to hollow and takes longer to build.")
    var gridY = defaults.gridY

    @Parameter("Height style", description: "What the height value means (gridz_define)")
    var heightStyle = defaults.heightStyle

    // One declaration for every height style, so they share one value
    @Parameter("Snap to 7 mm", description: "Round the height up to a multiple of 7 mm (enable_zsnap). In 7 mm units it is listed only for No lip (same height), whose height is 7 mm units plus the lip.")
    var snapHeight = defaults.snapHeight

    @Parameter("Lip style", description: "The stacking lip on top of the wall (style_lip). No lip removes it; No lip (same height) removes it and keeps the bin's overall height.")
    var lipStyle = defaults.lipStyle

    @Parameter("Compartments X", in: LiteLimits.compartments, unit: "compartments",
               description: "Number of compartments along X (divx), at most \(LiteLimits.compartmentsPerCell) per grid cell")
    var compartmentsX = defaults.compartmentsX

    @Parameter("Compartments Y", in: LiteLimits.compartments, unit: "compartments",
               description: "Number of compartments along Y (divy), at most \(LiteLimits.compartmentsPerCell) per grid cell. Under center tabs narrower than the compartment (Center, and Auto except in the first column and, with the lip, the last) more than one row of compartments is kept at least \(millimeters(LiteDesign.centerTabMinimumDepth)) mm deep, 2 per grid cell, since shallower ones leave the tabs loose.")
    var compartmentsY = defaults.compartmentsY

    @Parameter("Tab style", description: "The label tab of each compartment (style_tab). A tab narrower than the compartment needs a compartment over 53.2 mm wide. Bins under 21 mm tall have no tabs, and the style is listed for them only when their compartments are shallow enough for it to shape the hollow under the floor, as it does in the original.")
    var tabStyle = defaults.tabStyle

    @Parameter("Holes", description: "The holes in the bottom of each foot (style_hole): magnet holes, magnet and screw holes, or the same with a printable slit that bridges the magnet hole. The hollow keeps a wall as thick as the foot's (0.95 mm) beside each hole and 1.9 mm over a magnet hole, but over a screw hole only 0.25 mm, as in the original. Feet smaller than a grid cell (Auto base division on a grid size that ends in a half cell) get holes only with Only corners.")
    var holeStyle = defaults.holeStyle

    @Parameter("Only corners", description: "Holes only at the four outer corners of the bin, not under every foot (only_corners). Not listed for a 1 x 1 bin, whose corner holes are its foot's.")
    var onlyCorners = defaults.onlyCorners

    @Parameter("Base division X", description: "Feet per grid cell along X (div_base_x). Auto picks it from the grid size: two along a size that ends in a half cell, otherwise one, so it is listed only for a width that ends in a half cell. Each foot is hollowed on its own.")
    var baseDivisionX = defaults.baseDivisionX

    @Parameter("Base division Y", description: "Feet per grid cell along Y (div_base_y). Auto picks it from the grid size: two along a size that ends in a half cell, otherwise one, so it is listed only for a depth that ends in a half cell. Each foot is hollowed on its own.")
    var baseDivisionY = defaults.baseDivisionY

    @Parameter("Bottom thickness", in: LiteLimits.bottomThickness, step: LiteLimits.bottomThicknessStep, unit: "mm",
               description: "Thickness of the floor under the hollow feet (bottom_layer). The compartments reach down into the feet to this floor.")
    var bottomThickness = defaults.bottomThickness

    @Parameter("Color", description: "The color of the bin in the downloaded 3MF. It does not change the geometry.")
    var color = defaults.color

    // The reads, in the order the page lists the controls

    var input = defaults
    input.gridX = gridX
    input.gridY = gridY
    input.heightStyle = heightStyle

    // Each height control is declared in the case of its style, so only the active one is listed.
    // The heights step by whole millimeters; with the lip removed, `validated()` raises the lowest
    // overall height by the lip (Q2).
    switch heightStyle {
    case .sevenMillimeterUnits:
        @Parameter("Height", in: LiteLimits.unitsHeight, step: 1, unit: "units",
                   description: "Bin height in 7 mm Gridfinity units, without the lip (gridz)")
        var unitsHeight = defaults.unitsHeight
        input.unitsHeight = unitsHeight
    case .internalHeight:
        @Parameter("Internal height", in: LiteLimits.internalHeight, step: 1, unit: "mm",
                   description: "Height inside the bin in millimeters, from the top of the feet (gridz)")
        var internalHeight = defaults.internalHeight
        input.internalHeight = internalHeight
    case .externalHeight:
        @Parameter("Overall height", in: LiteLimits.externalHeight, step: 1, unit: "mm",
                   description: "Overall outside height of the bin in millimeters (gridz). The regular lip adds 3.55 mm above it.")
        var externalHeight = defaults.externalHeight
        input.externalHeight = externalHeight
    }

    input.lipStyle = lipStyle
    // In units the height is a multiple of 7 mm unless the lip is removed and the height kept
    if heightStyle != .sevenMillimeterUnits || LiteDesign(input.configuration).snapChangesHeight {
        input.snapHeight = snapHeight
    }
    input.compartmentsX = compartmentsX
    input.compartmentsY = compartmentsY
    // Bins under 21 mm have no tabs (Q26), but shallow compartments still take the tall bin's
    // tab pieces into the hollow
    if LiteDesign(input.configuration).tabStyleChangesPart {
        input.tabStyle = tabStyle
    }

    input.holeStyle = holeStyle
    // Only corners needs holes (Q22) and a bin other than one whole-cell foot. The base division is
    // read after it, but on that bin Auto and 1 give the same foot, so the default decides the same.
    if holeStyle != .none && LiteDesign(input.configuration).onlyCornersChangesPart {
        input.onlyCorners = onlyCorners
    }
    // Auto and 1 differ only along a grid size that ends in a half cell
    let grid = LiteDesign(input.configuration)
    if grid.baseDivisionXChangesPart { input.baseDivisionX = baseDivisionX }
    if grid.baseDivisionYChangesPart { input.baseDivisionY = baseDivisionY }
    input.bottomThickness = bottomThickness

    let design = LiteDesign(input.configuration)

    Metadata(
        title: "Gridfinity Lite Bin",
        description: """
        A Gridfinity lite bin: compartments with label tabs whose floor reaches down into hollow \
        feet, for less plastic and print time, on feet with magnet or screw holes. Every foot is \
        hollowed, so a large lite bin takes longer to build than a small one.

        Bin: \(cells(design.configuration.gridX)) x \(cells(design.configuration.gridY)) cells, \
        \(millimeters(design.width)) x \(millimeters(design.depth)) x \(millimeters(design.topHeight)) mm

        Original Gridfinity system by Zachary Freedman and Voidstar Lab LLC. Lite bin design from \
        gridfinity-rebuilt-openscad by Kenneth Hodson. This is a port to Swift and Cadova.
        """,
        author: "David Green (port)",
        license: "MIT"
    )

    await Model("Lite bin") {
        // The design already stands on its feet at z = 0, centered on the origin in X and Y
        design.productionGeometry().inPart(name: "Lite bin", color: color)
    }
}
