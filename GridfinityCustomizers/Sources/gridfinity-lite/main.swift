import Cadova
import GridfinityModels

// The lite bin customizer's project. Task 7 of the lite bin plan fills it in.
await Project(packageRelative: "Models") {
    await Model("Lite bin") {
        Box([10, 10, 10])
    }
}
