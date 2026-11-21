import Foundation
import Cadova
import GridfinityModels

// The web customizer's project. Built natively (`swift run gridfinity-vase`), every parameter has
// its default value, so this writes the default bin and base to Models/.
//
// Where a parameter is read decides which tabs list it. Cadova lists a parameter on every tab when
// the project's own content reads it, and on a model's tab when that model reads it; a declaration
// alone lists nothing. So:
// - the printer settings (line width, layer height, bottom layers) are read in the project body,
//   so both tabs list them first, and the page description reports them;
// - every other parameter is declared in the project body and read inside the models that use
//   it: the bin's settings in "Vase bin", the magnet holes in "Vase base", and the base
//   attachment and the color in both, so both tabs share one value;
// - the conditional controls are read only when they matter: the height control of the chosen
//   height style, the snap for the two millimeter styles, the funnels with tabs, the pinch with
//   the lip, the front inset with the scoop.
//
// Every default comes from `VaseInput.defaults`, and every range from `VaseLimits`.

let defaults = VaseInput.defaults

/// A length in mm as the page shows it: up to two decimals, without trailing zeros.
func millimeters(_ value: Double) -> String {
    var text = String(format: "%.2f", value)
    while text.hasSuffix("0") { text.removeLast() }
    if text.hasSuffix(".") { text.removeLast() }
    return text
}

/// The bottom layers as the description states them.
func bottomLayersText(_ n: Int) -> String {
    switch n {
    case ...0: "no bottom layers (the bin has no floor)"
    case 1: "1 bottom layer"
    default: "\(n) bottom layers"
    }
}

/// The tallest, widest bin at the thinnest layer, with as many compartments as the divider slab
/// cap allows: the example the Compartments description gives.
let tallThinBin: VaseConfiguration = {
    var input = defaults
    input.gridX = VaseLimits.gridSize.upperBound
    input.unitsHeight = VaseLimits.unitsHeight.upperBound
    input.layer = VaseLimits.layer.lowerBound
    input.compartments = VaseLimits.compartments.upperBound
    return input.configuration
}()

let compartmentsDescription = """
    Compartments along X (n_divx), at most \(VaseLimits.compartmentsPerCell) per grid cell. Each \
    extra compartment adds a divider, built one block per layer, and a bin has at most \
    \(VaseLimits.maxSlabs) such blocks, so tall bins with thin layers allow fewer compartments: \
    \(millimeters(tallThinBin.gridZ)) units at layer \(millimeters(tallThinBin.layer)) mm allows \
    \(tallThinBin.compartments).
    """

await Project(packageRelative: "Models") {
    @Parameter("Line width", in: VaseLimits.nozzle, step: 0.05, unit: "mm",
               description: "The slicer's extrusion width (nozzle). Walls, dividers and tabs are two lines wide, so set the same line width in the slicer.")
    var nozzle = defaults.nozzle

    @Parameter("Layer height", in: VaseLimits.layer, step: 0.05, unit: "mm",
               description: "The slicer's layer height (layer), at most the line width. The dividers are built one block per layer, so set the same layer height in the slicer.")
    var layer = defaults.layer

    @Parameter("Bottom layers", in: VaseLimits.bottomLayers, unit: "layers",
               description: "Solid layers at the bottom (bottom_layer), as set in the slicer. 0 leaves the bin without a floor; the base always has at least one.")
    var bottomLayers = defaults.bottomLayers

    @Parameter("Grid width", in: VaseLimits.gridSize, unit: "cells",
               description: "Bin width in 42 mm Gridfinity cells (gridx)")
    var gridX = defaults.gridX

    @Parameter("Grid depth", in: VaseLimits.gridSize, unit: "cells",
               description: "Bin depth in 42 mm Gridfinity cells (gridy)")
    var gridY = defaults.gridY

    @Parameter("Height style", description: "What the height value means (gridz_define)")
    var heightStyle = defaults.heightStyle

    @Parameter("Height", in: VaseLimits.unitsHeight, step: 1, unit: "units",
               description: "Bin height in 7 mm Gridfinity units (gridz). Bins of 3 units or less have no tabs.")
    var unitsHeight = defaults.unitsHeight

    @Parameter("Internal height", in: VaseLimits.internalHeight, step: 1, unit: "mm",
               description: "Height inside the bin in millimeters (gridz)")
    var internalHeight = defaults.internalHeight

    @Parameter("Overall height", in: VaseLimits.externalHeight, step: 1, unit: "mm",
               description: "Overall outside height of the bin in millimeters (gridz); with the lip, \(millimeters(VaseConfiguration().lipHeightAllowance)) mm of it is the lip")
    var externalHeight = defaults.externalHeight

    // One declaration for both millimeter styles, so they share one value
    @Parameter("Snap to 7 mm", description: "Round the height up to a multiple of 7 mm (enable_zsnap)")
    var snapHeight = defaults.snapHeight

    @Parameter("Compartments", in: VaseLimits.compartments, unit: "compartments",
               description: compartmentsDescription)
    var compartments = defaults.compartments

    @Parameter("Tab style", description: "How the label tabs are laid out (style_tab). Compartments too narrow for a 42 mm tab get broken tabs. Bins of 3 units or less, and bins whose tabs would reach below the bed, have none.")
    var tabStyle = defaults.tabStyle

    @Parameter("Funnels", description: "Finger grips behind the tabs (enable_funnel), where the compartments are wide enough")
    var funnel = defaults.funnel

    @Parameter("Stacking lip", description: "The lip on top that lets bins stack (enable_lip). Without it the wall is 0.95 mm thick, as in the original.")
    var lip = defaults.lip

    @Parameter("Pinch", description: "A groove in the lip that stiffens it (enable_pinch)")
    var pinch = defaults.pinch

    @Parameter("Scoop", description: "A ramp at the front for taking parts out, with a solid front wall (enable_scoop_chamfer)")
    var scoop = defaults.scoop

    @Parameter("Front inset", description: "A notch in the front wall that strengthens it around the scoop (enable_inset)")
    var inset = defaults.inset

    @Parameter("Magnet holes", description: "Magnet holes in the base (enable_holes)")
    var magnetHoles = defaults.magnetHoles

    @Parameter("Base attachment", description: "The cells whose floor gets an X-shaped slot for a base (style_base). None also leaves the cross off the base.")
    var baseStyle = defaults.baseStyle

    @Parameter("Color", description: "The color of the part in the downloaded 3MF. It does not change the geometry.")
    var color = defaults.color

    // The printer settings, read here so that both tabs list them

    var printer = defaults
    printer.nozzle = nozzle
    printer.layer = layer
    printer.bottomLayers = bottomLayers
    let printerInput = printer
    let settings = printerInput.configuration

    Metadata(
        title: "Gridfinity Spiral Vase Bin",
        description: """
        A Gridfinity bin for a slicer's spiral vase mode, with dividers, label tabs and a scoop, \
        and the base that presses into the X-shaped slots in its floor. The bin is one solid: \
        the slicer prints only its outline, and hairline cuts in the model make that outline \
        trace double walls and dividers. The preview cannot show the cuts. Print one base per \
        slotted cell, separately.

        Slicer settings for both parts: spiral vase mode, line width \(millimeters(settings.nozzle)) mm, \
        layer height \(millimeters(settings.layer)) mm, \(bottomLayersText(settings.bottomLayers)), no top layers.

        Original Gridfinity system by Zachary Freedman and Voidstar Lab LLC. Spiral vase design \
        from gridfinity-rebuilt-openscad by Kenneth Hodson. This is a port to Swift and Cadova.
        """,
        author: "David Green (port)",
        license: "MIT"
    )

    // The bin's settings, read only inside the bin model, in the order the bin tab lists them
    let binInput: @Sendable () -> VaseInput = {
        var input = printerInput
        input.gridX = gridX
        input.gridY = gridY
        input.heightStyle = heightStyle
        switch input.heightStyle {
        case .sevenMillimeterUnits:
            input.unitsHeight = unitsHeight
        case .internalHeight:
            input.internalHeight = internalHeight
            input.snapHeight = snapHeight
        case .externalHeight:
            input.externalHeight = externalHeight
            input.snapHeight = snapHeight
        }
        input.compartments = compartments
        input.tabStyle = tabStyle
        if input.tabStyle != .none { input.funnel = funnel }
        input.lip = lip
        if input.lip { input.pinch = pinch }
        input.scoop = scoop
        if input.scoop { input.inset = inset }
        input.baseStyle = baseStyle
        return input
    }

    // The base's settings, read only inside the base model
    let baseInput: @Sendable () -> VaseInput = {
        var input = printerInput
        input.magnetHoles = magnetHoles
        input.baseStyle = baseStyle
        return input
    }

    await Model("Vase bin") {
        VaseDesign(binInput().configuration).placedBin()
            .inPart(name: "Vase bin", color: color)
    }

    await Model("Vase base") {
        VaseDesign(baseInput().configuration).placedBase()
            .inPart(name: "Vase base", color: color)
    }
}
