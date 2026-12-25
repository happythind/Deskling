import Foundation

/// Rendering abstraction allowing Deskling v1.0 (2D CoreGraphics vector art) and
/// v2.0 (3D SceneKit/RealityKit characters) to share the exact same physics, AI, and sensing engine.
public protocol CharacterRendererProtocol {
    var dimension: RenderDimension { get }
}
