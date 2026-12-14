import ARKit
import SceneKit

/// The title track: open your mouth and a rainbow pours out.
final class BlarfFilter: FaceFilter {
    init() { super.init(id: "blarf", name: "Blarf", icon: "🌈") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let rainbow = SCNParticleSystem()
        rainbow.birthRate = 0
        rainbow.particleLifeSpan = 1.4
        rainbow.particleLifeSpanVariation = 0.3
        rainbow.particleSize = 0.006
        rainbow.particleSizeVariation = 0.003
        rainbow.particleImage = Parts.dot
        rainbow.emitterShape = SCNSphere(radius: 0.01)
        rainbow.emittingDirection = SCNVector3(0, -0.3, 1)  // out of the mouth, a little downward
        rainbow.spreadingAngle = 20
        rainbow.particleVelocity = 0.35
        rainbow.particleVelocityVariation = 0.1
        rainbow.acceleration = SCNVector3(0, -1.2, 0)  // gravity, in world space
        rainbow.isLightingEnabled = false
        rainbow.blendMode = .alpha

        // Each drop runs through the rainbow as it ages, so the stream comes out in bands.
        let colors = CAKeyframeAnimation()
        let bands: [UIColor] = [.red, .orange, .yellow, .green, .cyan, .blue, .purple]
        colors.values = bands as [Any]
        colors.keyTimes = [0, 0.16, 0.33, 0.5, 0.66, 0.83, 1]
        colors.duration = 1
        rainbow.propertyControllers = [.color: SCNParticlePropertyController(animation: colors)]

        let mouth = SCNNode()
        mouth.name = "mouth"
        mouth.position = FaceSpot.mouth
        mouth.addParticleSystem(rainbow)
        root.addChildNode(mouth)
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        guard let mouth = node.childNode(withName: "mouth", recursively: false),
              let rainbow = mouth.particleSystems?.first else { return }
        let open = face.amount(.jawOpen)
        mouth.position.y = FaceSpot.mouth.y - open * 0.02  // follow the jaw down
        rainbow.birthRate = open > 0.3 ? CGFloat(300 + 900 * open) : 0
    }
}
