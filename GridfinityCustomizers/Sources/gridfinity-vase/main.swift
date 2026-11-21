import Cadova
import GridfinityModels

// The spiral vase customizer's project. Task 18 of the phase 4 plan fills it in.
await Project(packageRelative: "Models") {
    await Model("Vase bin") {
        Box([1, 1, 1])
    }
}
