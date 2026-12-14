import ARKit
import SceneKit

/// Green skin and wobbly antennae whose tips swell when the eyebrows go up.
final class AlienFilter: FaceFilter {
    init() { super.init(id: "alien", name: "Alien", icon: "👽") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()

        let skin = Parts.material(UIColor(red: 0.35, green: 0.85, blue: 0.30, alpha: 1),
                                  glow: UIColor(red: 0.04, green: 0.18, blue: 0.04, alpha: 1))
        root.addChildNode(Parts.faceMesh(device: device, material: skin))

        let stalk = Parts.material(UIColor(red: 0.30, green: 0.75, blue: 0.25, alpha: 1))
        let bulb = Parts.material(UIColor(red: 0.85, green: 1.0, blue: 0.3, alpha: 1), shiny: true,
                                  glow: UIColor(red: 0.5, green: 0.7, blue: 0.1, alpha: 1))

        for side: Float in [-1, 1] {
            let antenna = SCNNode()
            antenna.name = "antenna"
            antenna.position = SCNVector3(side * 0.025, FaceSpot.topOfHead + 0.005, 0.02)
            antenna.eulerAngles.z = -side * 0.3

            antenna.addChildNode(Parts.node(SCNCylinder(radius: 0.0025, height: 0.07), stalk,
                                            at: SCNVector3(0, 0.035, 0)))
            let tip = Parts.node(SCNSphere(radius: 0.009), bulb, at: SCNVector3(0, 0.072, 0))
            tip.name = "tip"
            antenna.addChildNode(tip)

            let sway: CGFloat = side > 0 ? 0.25 : -0.25
            let wobble = SCNAction.sequence([
                .rotateBy(x: 0, y: 0, z: sway, duration: 0.45),
                .rotateBy(x: 0, y: 0, z: -sway, duration: 0.45),
            ])
            wobble.timingMode = .easeInEaseOut
            antenna.runAction(.repeatForever(wobble))

            root.addChildNode(antenna)
        }
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let size = 1 + face.amount(.browInnerUp) * 1.2
        node.enumerateChildNodes { child, _ in
            if child.name == "tip" { child.scale = SCNVector3(size, size, size) }
        }
    }
}
