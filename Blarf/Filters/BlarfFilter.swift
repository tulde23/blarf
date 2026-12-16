import ARKit
import SceneKit

/// The title track: open your mouth and a rainbow pours out.
final class BlarfFilter: FaceFilter {
    init() { super.init(id: "blarf", name: "Blarf", icon: "🌈") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        // Six streams side by side, one to a color, fanning out as they fall.
        let mouth = SCNNode()
        mouth.name = "mouth"
        mouth.position = FaceSpot.mouth
        for (i, color) in Self.bands.enumerated() {
            let across = Float(i) - 2.5
            let band = Particles.system(size: 0.006, life: 1.2, speed: 0.3,
                                        direction: SCNVector3(across * 0.09, -0.2, 1),  // out of the mouth, a little downward
                                        spread: 4, gravity: -1.2, color: color, shape: SCNSphere(radius: 0.004))
            band.propertyControllers = nil  // solid all the way down
            mouth.addChildNode(Particles.emitter("band\(i)", at: SCNVector3(across * 0.005, 0, 0), band))
        }
        root.addChildNode(mouth)
        return root
    }

    private static let bands: [UIColor] = [(1, 0.3, 0.43), (1, 0.55, 0.26), (1, 0.82, 0.25), (0.24, 0.81, 0.57), (0.3, 0.62, 1), (0.61, 0.36, 0.9)]
        .map { (red: CGFloat, green: CGFloat, blue: CGFloat) in UIColor(red: red, green: green, blue: blue, alpha: 1) }

    override func update(node: SCNNode, face: Face) {
        guard let mouth = node.child("mouth") else { return }
        let open = face.mouthOpen
        mouth.position.y = FaceSpot.mouth.y - open * 0.02  // follow the jaw down
        for i in Self.bands.indices { mouth.child("band\(i)")?.emit(open > 0.3 ? CGFloat(80 + 170 * open) : 0) }
    }
}
