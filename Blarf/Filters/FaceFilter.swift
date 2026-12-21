import ARKit
import SceneKit

/// One face filter: it builds the props for a face and keeps them in step as the face moves.
///
/// Props are placed in the face anchor's space: meters, origin in the middle of the head,
/// +y up, +z out through the nose toward the camera. `FaceSpot` has rough landmarks.
///
/// Both methods are called on SceneKit's render thread, never the main thread.
class FaceFilter: Identifiable {
    let id: String
    let name: String
    let icon: String

    /// Where this filter's size slider starts, 0...1, or nil if it has none.
    let startingAmount: Double?

    /// The slider, 0...1. Set on the main thread, read on the render thread.
    var amount: Double {
        get { lock.lock(); defer { lock.unlock() }; return slider }
        set { lock.lock(); slider = newValue; lock.unlock() }
    }
    private var slider: Double
    private let lock = NSLock()

    init(id: String, name: String, icon: String, startingAmount: Double? = nil) {
        self.id = id
        self.name = name
        self.icon = icon
        self.startingAmount = startingAmount
        slider = startingAmount ?? 0
    }

    /// The props for one face. Any `FaceMeshNode` in the tree is kept matched to the
    /// face automatically, so a face mesh or an occluder needs no code in `update`.
    func makeNode(device: MTLDevice) -> SCNNode { SCNNode() }

    /// Called every frame the face is updated: drive props from its expressions here.
    func update(node: SCNNode, face: Face) {}

    /// Whether this filter bends the picture.
    var isBendy: Bool { false }

    /// How to bend the finished picture (a funhouse mirror). Called every frame after `update`,
    /// with the renderer and the screen's size in points, to find where the face is on screen.
    func bend(face: Face, node: SCNNode, renderer: SCNSceneRenderer, screen: CGSize) -> Bend? { nil }
}

/// Rough landmarks in face-anchor space. Good enough for props; tune by eye on a device.
enum FaceSpot {
    static let noseTip = SCNVector3(0, -0.004, 0.072)
    static let mouth = SCNVector3(0, -0.047, 0.058)
    static let eyeLine: Float = 0.027
    static let topOfHead: Float = 0.105
}

/// Building blocks shared by the filters.
enum Parts {
    /// An invisible copy of the face that hides whatever is behind it (glasses arms, the far
    /// side of a hat), so props look like they wrap around the head instead of floating on it.
    static func occluder(device: MTLDevice) -> SCNNode {
        let hider = SCNMaterial()
        hider.colorBufferWriteMask = []
        // Not the forehead above the tracked face: it would hide hats and ears.
        let node = FaceMeshNode(material: hider, forehead: false)
        node.renderingOrder = -1
        return node
    }

    /// The face itself as a mesh with its own material (holes left for the eyes and mouth).
    /// `textured` lets the material paint a picture on it, laid out as `FaceMeshNode.spot` says.
    static func faceMesh(device: MTLDevice, material: SCNMaterial, textured: Bool = false) -> SCNNode {
        FaceMeshNode(material: material, forehead: true, textured: textured)
    }

    static func material(_ color: UIColor, shiny: Bool = false, glow: UIColor? = nil) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = color
        m.specular.contents = shiny ? UIColor.white : UIColor(white: 0.15, alpha: 1)
        m.shininess = shiny ? 60 : 8
        if let glow { m.emission.contents = glow }
        return m
    }

    static func node(_ geometry: SCNGeometry, _ material: SCNMaterial, at position: SCNVector3) -> SCNNode {
        geometry.firstMaterial = material
        let n = SCNNode(geometry: geometry)
        n.position = position
        return n
    }

    /// A soft round dot, for particles.
    static let dot: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { ctx in
        UIColor.white.setFill()
        ctx.cgContext.fillEllipse(in: CGRect(x: 2, y: 2, width: 28, height: 28))
    }
}
