import Cadova
import GridfinityModels

// The standard bin customizer's project. Task 9 of the standard bin plan fills it in.
await Project(packageRelative: "Models") {
    await Model("Bin") {
        Box([10, 10, 10])
    }
}
