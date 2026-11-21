import Cadova
import GridfinityRebuilt

extension VaseGeometry {
    /// `profile_tab` (lines 459 to 464): the tab's 2D wedge, its tip at the origin, widening
    /// along +x to `tabRun` with half height `tabRise`.
    func profileTab() -> any Geometry2D {
        copyMirror2D(Polygon([[0, 0], [tabRun, 0], [tabRun, tabRise]]), along: .y)
    }

    /// `block_tab_base(del)` (lines 502 to 509): the wedge with a cell-long block behind it,
    /// outside the bin, offset by `del` with sharp corners.
    func tabBase(delta del: Double) -> any Geometry2D {
        offsetDelta(
            Union {
                profileTab()
                Rectangle([l, tabRise * 2]).translated(x: tabRun, y: -tabRise)
            },
            del
        )
    }

    /// `transform_vtab_base(a)` (lines 490 to 495): extrudes a tab profile `a` long, centered on
    /// x = 0, and stands it against the -Y wall. `rotate([90, 0, 270])` turns the profile's x
    /// into -Y and its y into Z: the tip is at y = tabRun - l * gy / 2 + 0.25 and the wedge's
    /// middle at z = height + 2.1 - tabRise.
    func vtabBase(length a: Double, _ profile: any Geometry2D) -> any Geometry3D {
        profile.extruded(height: a).translated(z: -a / 2)
            .rotated(x: 90°, z: 270°)
            .translated(y: tabRun - l * gy / 2 + 0.25, z: -tabRise + height + 2.1)
    }

    /// `transform_style` (lines 439 to 445): one copy per tab, `spacing` apart and centered,
    /// each moved by `dEdge` for the auto, right and left styles.
    func styled(_ g: any Geometry3D) -> any Geometry3D {
        Union {
            for i in 1...tabCopies {
                g.translated(x: Double(i - 1) * spacing + (shiftAuto(i, tabCopies) + shift) * dEdge)
            }
        }
        .translated(x: -Double(tabCopies - 1) * spacing / 2)
    }

    /// The tab length of lines 111 and 393: a compartment less `r_fo1` for the continuous and
    /// broken styles, `d_tabw` for the others.
    var tabLength: Double {
        tabStyle.rawValue < 2 ? gx * l / Double(tabCopies) - 0.5 - d.rFo1 : Self.dTabw
    }

    /// The tab solids of `block_vase_base` (lines 386 to 395): each wedge clipped to the bin's
    /// inside; the clip moves with its copy, as in the original.
    func tabSolids() -> any Geometry3D {
        styled(vase().intersecting { vtabBase(length: tabLength, profileTab()) })
    }

    /// The tab cutter of `gridfinityVase` (lines 109 to 112) and `block_divider` (lines 315 to
    /// 318): the tab shrunk by `nozzle * sqrt(2)` and `nozzle * 4` shorter. Cut from the tab
    /// solid, it leaves a hollow tab whose skin the vase perimeter traces; the block behind the
    /// wedge opens the hollow through the outer wall.
    func tabCutter() -> any Geometry3D {
        styled(vtabBase(length: tabLength - c.nozzle * 4, tabBase(delta: -c.nozzle * 2.0.squareRoot())))
    }

    /// `block_tab(del)` with `transform_vtab` (lines 485 to 500; `b` is always 1): a tab block
    /// as wide as the bin less `r_fo1` and four lines, offset by `del`.
    func blockTab(_ del: Double) -> any Geometry3D {
        vtabBase(length: gx * l - 0.5 - d.rFo1 - c.nozzle * 4, tabBase(delta: del))
    }
}
