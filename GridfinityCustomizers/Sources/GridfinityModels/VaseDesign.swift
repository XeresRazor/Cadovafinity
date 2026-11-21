import Cadova
import GridfinityRebuilt

/// The vase bin and base of a configuration, placed as the downloads place them: on the bed.
///
/// The configuration must be validated (`VaseConfiguration.validated()`, which
/// `VaseInput.configuration` applies). `VaseDesign` builds what it is given: values outside
/// `VaseLimits` can trap (no compartments, or a grid of 0 cells) or build broken geometry.
public struct VaseDesign: Sendable {
    public let configuration: VaseConfiguration
    public let geometry: VaseGeometry

    public init(_ configuration: VaseConfiguration) {
        self.configuration = configuration
        geometry = VaseGeometry(configuration)
    }

    /// The height of the bin's lowest point in OpenSCAD's placement: 0, or `layer + 0.01` for a
    /// bin without bottom layers (Q16).
    public var binFloorZ: Double { configuration.bottomLayers <= 0 ? configuration.layer + 0.01 : 0 }

    /// The bin with its lowest point at z = 0.
    public func placedBin() -> any Geometry3D { geometry.bin().translated(z: -binFloorZ) }

    /// The base, upright with its foot on the bed: OpenSCAD's base spans -hBase to dBottom.
    public func placedBase() -> any Geometry3D { geometry.base().translated(z: geometry.d.hBase) }
}
