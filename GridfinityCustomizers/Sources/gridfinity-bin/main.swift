import Foundation
import Cadova
import GridfinityModels

// The web customizer's project. Built natively (`swift run gridfinity-bin`), every parameter has
// its default value, so this writes `Models/Bin.3mf` for the default bin.
//
// The page lists a parameter only when the build reads it, in the order the reads happen. The
// parameters are declared in the project body, where a declaration alone lists nothing, and read
// only when they matter:
// - the height control of the chosen height style (declared inside its case, so only the active
//   one is listed), and Snap to 7 mm only for the two millimeter styles;
// - the compartment settings only for the Compartments interior, and Tab style only when the bin
//   is tall enough to have tabs (Q26); the cylinder settings only for the Cylinders interior; the
//   internal block height only for the Solid interior (Q3);
// - Only corners only for the hole styles that use it, Magnet to Magnet and screw (printable
//   slit) (Q6, Q22).
//
// Every default comes from `BinInput.defaults`, and every range from `BinLimits`.

let defaults = BinInput.defaults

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
    @Parameter("Grid width", in: BinLimits.gridSize, step: BinLimits.gridStep, unit: "cells",
               description: "Bin width in 42 mm Gridfinity cells, in steps of half a cell (gridx)")
    var gridX = defaults.gridX

    @Parameter("Grid depth", in: BinLimits.gridSize, step: BinLimits.gridStep, unit: "cells",
               description: "Bin depth in 42 mm Gridfinity cells, in steps of half a cell (gridy)")
    var gridY = defaults.gridY

    @Parameter("Height style", description: "What the height value means (gridz_define)")
    var heightStyle = defaults.heightStyle

    // One declaration for both millimeter styles, so they share one value
    @Parameter("Snap to 7 mm", description: "Round the height up to a multiple of 7 mm (enable_zsnap)")
    var snapHeight = defaults.snapHeight

    @Parameter("Lip style", description: "The stacking lip on top of the wall (style_lip). No lip removes it; No lip (same height) removes it and keeps the bin's overall height.")
    var lipStyle = defaults.lipStyle

    @Parameter("Interior", description: "What fills the bin: compartments with label tabs and a finger scoop (divx, divy), cylindrical holes (cdivx, cdivy), or a solid block")
    var interior = defaults.interior

    @Parameter("Compartments X", in: BinLimits.compartments, unit: "compartments",
               description: "Number of compartments along X (divx), at most 4 per grid cell")
    var compartmentsX = defaults.compartmentsX

    @Parameter("Compartments Y", in: BinLimits.compartments, unit: "compartments",
               description: "Number of compartments along Y (divy), at most 4 per grid cell. With a scoop and a label tab across the whole compartment (Full, or any tab on compartments up to 53.2 mm wide), at most 2 per grid cell: the tab covers the top of a shallower compartment and closes it. A bin half a cell deep with the regular lip gets no such tab.")
    var compartmentsY = defaults.compartmentsY

    @Parameter("Tab style", description: "The label tab of each compartment (style_tab). A tab narrower than the compartment needs a compartment over 53.2 mm wide. Bins under 21 mm tall have no tabs. With a scoop, a tab across the whole compartment allows at most 2 compartments per grid cell along Y.")
    var tabStyle = defaults.tabStyle

    @Parameter("Scoop", in: BinLimits.scoop, step: 0.1,
               description: "The finger scoop at the front of each compartment (scoop): 0 is none, 1 is full size")
    var scoop = defaults.scoop

    @Parameter("Cylinders X", in: BinLimits.cylinders, unit: "cylinders",
               description: "Number of cylindrical holes along X (cdivx). Cylinders along X that overlap the next ones on their axis are limited to 100 overlapping pairs; above that the count along X is lowered.")
    var cylindersX = defaults.cylindersX

    @Parameter("Cylinders Y", in: BinLimits.cylinders, unit: "cylinders",
               description: "Number of cylindrical holes along Y (cdivy). Cylinders along Y that overlap the next ones on their axis are limited to 100 overlapping pairs; above that the count along Y is lowered.")
    var cylindersY = defaults.cylindersY

    @Parameter("Cylinder diameter", in: BinLimits.cylinderDiameter, unit: "mm",
               description: "Diameter of each cylindrical hole (cd)")
    var cylinderDiameter = defaults.cylinderDiameter

    @Parameter("Cylinder height", in: BinLimits.cylinderHeight, unit: "mm",
               description: "How far each hole reaches past the recess floor; the hole is twice this long, centered on it (ch)")
    var cylinderHeight = defaults.cylinderHeight

    @Parameter("Recess depth", in: BinLimits.cylinderDepth, unit: "mm",
               description: "Depth of the recess at the top of the block that the cylinders start from (c_depth)")
    var cylinderDepth = defaults.cylinderDepth

    @Parameter("Cylinder orientation", description: "The direction of the cylindrical holes (c_orientation)")
    var cylinderOrientation = defaults.cylinderOrientation

    @Parameter("Internal block height", in: BinLimits.internalBlockHeight, unit: "mm",
               description: "Height of the solid block inside the bin (height_internal); 0 keeps the default")
    var internalBlockHeight = defaults.internalBlockHeight

    @Parameter("Holes", description: "The holes in the bottom of each foot (style_hole): magnet holes, magnet and screw holes, the same with a printable slit that bridges the magnet hole, or Gridfinity Refined holes that hold magnets without glue. Sub-divided feet (half cells, or a base division above 1) get holes only with Only corners.")
    var holeStyle = defaults.holeStyle

    @Parameter("Only corners", description: "Holes only at the four outer corners of the bin, not under every foot (only_corners)")
    var onlyCorners = defaults.onlyCorners

    @Parameter("Base division X", description: "Feet per grid cell along X (div_base_x). Auto picks it from the grid size.")
    var baseDivisionX = defaults.baseDivisionX

    @Parameter("Base division Y", description: "Feet per grid cell along Y (div_base_y). Auto picks it from the grid size.")
    var baseDivisionY = defaults.baseDivisionY

    @Parameter("Color", description: "The color of the bin in the downloaded 3MF. It does not change the geometry.")
    var color = defaults.color

    // The reads, in the order the page lists the controls

    var input = defaults
    input.gridX = gridX
    input.gridY = gridY
    input.heightStyle = heightStyle

    // Each height control is declared in the case of its style, so only the active one is listed
    switch heightStyle {
    case .sevenMillimeterUnits:
        @Parameter("Height", in: BinLimits.unitsHeight, step: 1, unit: "units",
                   description: "Bin height in 7 mm Gridfinity units, without the lip (gridz)")
        var unitsHeight = defaults.unitsHeight
        input.unitsHeight = unitsHeight
    case .internalHeight:
        @Parameter("Internal height", in: BinLimits.internalHeight, step: 1, unit: "mm",
                   description: "Height inside the bin in millimeters (gridz)")
        var internalHeight = defaults.internalHeight
        input.internalHeight = internalHeight
        input.snapHeight = snapHeight
    case .externalHeight:
        @Parameter("Overall height", in: BinLimits.externalHeight, step: 1, unit: "mm",
                   description: "Overall outside height of the bin in millimeters (gridz). The regular lip adds 3.55 mm above it.")
        var externalHeight = defaults.externalHeight
        input.externalHeight = externalHeight
        input.snapHeight = snapHeight
    }

    input.lipStyle = lipStyle
    input.interior = interior

    switch interior {
    case .compartments:
        input.compartmentsX = compartmentsX
        input.compartmentsY = compartmentsY
        // Bins under 21 mm have no tabs (Q26); only the height decides it
        if BinDesign(input.configuration).tabsPossible {
            input.tabStyle = tabStyle
        }
        input.scoop = scoop
    case .cylinders:
        input.cylindersX = cylindersX
        input.cylindersY = cylindersY
        input.cylinderDiameter = cylinderDiameter
        input.cylinderHeight = cylinderHeight
        input.cylinderDepth = cylinderDepth
        input.cylinderOrientation = cylinderOrientation
    case .solid:
        input.internalBlockHeight = internalBlockHeight
    }

    input.holeStyle = holeStyle
    // Only the magnet and screw styles offer it (Q6, Q22)
    if [.magnet, .magnetAndScrew, .magnetAndScrewSlit].contains(holeStyle) {
        input.onlyCorners = onlyCorners
    }

    input.baseDivisionX = baseDivisionX
    input.baseDivisionY = baseDivisionY

    let design = BinDesign(input.configuration)

    Metadata(
        title: "Gridfinity Bin",
        description: """
        A Gridfinity bin: compartments with label tabs and a finger scoop, cylindrical holes, or a \
        solid block, on feet with magnet, screw or press-fit magnet holes.

        Bin: \(cells(design.configuration.gridX)) x \(cells(design.configuration.gridY)) cells, \
        \(millimeters(design.width)) x \(millimeters(design.depth)) x \(millimeters(design.topHeight)) mm

        Original Gridfinity system by Zachary Freedman and Voidstar Lab LLC. Bin design from \
        gridfinity-rebuilt-openscad by Kenneth Hodson. This is a port to Swift and Cadova.
        """,
        author: "David Green (port)",
        license: "MIT"
    )

    await Model("Bin") {
        // The design already stands on its feet at z = 0, centered on the origin in X and Y
        design.productionGeometry().inPart(name: "Bin", color: color)
    }
}
