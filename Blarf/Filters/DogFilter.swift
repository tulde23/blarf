import ARKit
import SceneKit

/// Floppy ears, a shiny nose, and a tongue that comes out when the mouth opens.
final class DogFilter: FaceFilter {
    init() { super.init(id: "dog", name: "Pup", icon: "🐶") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let fur = Parts.material(UIColor(red: 0.55, green: 0.36, blue: 0.20, alpha: 1))
        let pink = Parts.material(UIColor(red: 1.0, green: 0.62, blue: 0.72, alpha: 1))

        for side: Float in [-1, 1] {
            let ear = Parts.node(SCNSphere(radius: 0.035), fur,
                                 at: SCNVector3(side * 0.065, FaceSpot.topOfHead, -0.005))
            ear.scale = SCNVector3(0.55, 1.3, 0.25)
            ear.eulerAngles.z = -side * 0.4  // tip the tops outward
            ear.addChildNode(Parts.node(SCNSphere(radius: 0.026), pink, at: SCNVector3(0, -0.003, 0.012)))
            root.addChildNode(ear)
        }

        let nose = Parts.node(SCNSphere(radius: 0.014), Parts.material(.black, shiny: true), at: FaceSpot.noseTip)
        nose.scale = SCNVector3(1.4, 1.0, 0.9)
        root.addChildNode(nose)

        let tongue = Parts.node(SCNCapsule(capRadius: 0.014, height: 0.05),
                                Parts.material(UIColor(red: 1.0, green: 0.35, blue: 0.5, alpha: 1), shiny: true),
                                at: FaceSpot.mouth)
        tongue.name = "tongue"
        tongue.pivot = SCNMatrix4MakeTranslation(0, 0.025, 0)  // hang from its top edge
        tongue.isHidden = true
        root.addChildNode(tongue)

        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        guard let tongue = node.childNode(withName: "tongue", recursively: false) else { return }
        let open = face.amount(.jawOpen)
        tongue.isHidden = open < 0.2
        tongue.scale = SCNVector3(1, 0.3 + open * 1.3, 0.35)
    }
}
