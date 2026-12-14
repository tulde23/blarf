import ARKit
import SceneKit

/// Tall ears (one flopped over until you raise your eyebrows), whiskers, and buck teeth.
final class BunnyFilter: FaceFilter {
    init() { super.init(id: "bunny", name: "Bunny", icon: "🐰") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let white = Parts.material(UIColor(white: 0.97, alpha: 1))
        let pink = Parts.material(UIColor(red: 1, green: 0.65, blue: 0.75, alpha: 1))

        for side: Float in [-1, 1] {
            let ear = SCNNode()
            ear.name = side > 0 ? "floppy" : "ear"
            ear.position = SCNVector3(side * 0.03, 0.095, -0.005)
            ear.eulerAngles.z = -side * 0.18
            let outer = Parts.node(SCNCapsule(capRadius: 0.018, height: 0.11), white, at: SCNVector3(0, 0.055, 0))
            outer.scale = SCNVector3(1, 1, 0.35)
            outer.addChildNode(Parts.node(SCNCapsule(capRadius: 0.011, height: 0.08), pink, at: SCNVector3(0, 0, 0.012)))
            ear.addChildNode(outer)
            root.addChildNode(ear)
        }

        root.addChildNode(Parts.ball(0.009, pink, at: FaceSpot.noseTip))
        root.addChildNode(Parts.whiskers(UIColor(white: 0.25, alpha: 1)))

        let teeth = SCNNode()
        teeth.name = "teeth"
        teeth.position = SCNVector3(0, -0.04, 0.066)
        for side: Float in [-1, 1] {
            teeth.addChildNode(Parts.node(SCNBox(width: 0.0075, height: 0.012, length: 0.003, chamferRadius: 0.001),
                                          white, at: SCNVector3(side * 0.0042, 0, 0)))
        }
        root.addChildNode(teeth)
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let perk = min(1, face.browsUp * 2)
        node.child("floppy")?.eulerAngles.z = -0.18 - 1.3 * (1 - perk)
        node.child("teeth")?.isHidden = face.mouthOpen < 0.12 && face.smile < 0.3
    }
}

/// Pointy ears that flatten when you frown, a pink nose, and whiskers that twitch when you smile.
final class KittyFilter: FaceFilter {
    init() { super.init(id: "kitty", name: "Kitty", icon: "🐱") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let fur = Parts.material(UIColor(red: 1, green: 0.6, blue: 0.25, alpha: 1))
        let pink = Parts.material(UIColor(red: 1, green: 0.62, blue: 0.72, alpha: 1))

        for side: Float in [-1, 1] {
            let ear = SCNNode()
            ear.name = "ear"
            ear.position = SCNVector3(side * 0.05, 0.088, -0.005)
            ear.eulerAngles.z = -side * 0.3
            ear.addChildNode(Parts.node(SCNPyramid(width: 0.045, height: 0.05, length: 0.012), fur, at: SCNVector3(0, 0, 0)))
            ear.addChildNode(Parts.node(SCNPyramid(width: 0.028, height: 0.032, length: 0.006), pink, at: SCNVector3(0, 0.003, 0.005)))
            root.addChildNode(ear)
        }

        let nose = Parts.ball(0.008, pink, at: SCNVector3(0, -0.004, 0.074))
        nose.scale = SCNVector3(1.3, 0.9, 0.8)
        root.addChildNode(nose)
        root.addChildNode(Parts.whiskers(UIColor(white: 0.15, alpha: 1)))
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let grumpy = face.browsDown
        node.enumerateChildNodes { child, _ in
            if child.name == "ear" { child.eulerAngles.x = -grumpy * 0.9 }
        }
        node.child("whiskers")?.position.y = face.smile * 0.006
    }
}

/// A pink snout that puffs up with your cheeks, and floppy pig ears.
final class PiggyFilter: FaceFilter {
    init() { super.init(id: "piggy", name: "Piggy", icon: "🐷") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let pink = Parts.material(UIColor(red: 1, green: 0.62, blue: 0.72, alpha: 1), shiny: true)
        let dark = Parts.material(UIColor(red: 0.75, green: 0.3, blue: 0.42, alpha: 1))

        // The cylinder's axis turns to point out of the face, so its front is local +y.
        let snout = Parts.node(SCNCylinder(radius: 0.02, height: 0.022), pink, at: SCNVector3(0, -0.01, 0.07))
        snout.name = "snout"
        snout.eulerAngles.x = .pi / 2
        for side: Float in [-1, 1] {
            let nostril = Parts.ball(0.0045, dark, at: SCNVector3(side * 0.007, 0.011, 0))
            nostril.scale = SCNVector3(0.8, 0.4, 1.3)
            snout.addChildNode(nostril)
        }
        root.addChildNode(snout)

        for side: Float in [-1, 1] {
            let ear = Parts.node(SCNPyramid(width: 0.04, height: 0.045, length: 0.01), pink,
                                 at: SCNVector3(side * 0.06, 0.088, 0))
            ear.eulerAngles = SCNVector3(0.5, 0, -side * 0.5)
            root.addChildNode(ear)
        }
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let s = 1 + face.puff * 0.6 + face.sneer * 0.3
        node.child("snout")?.scale = SCNVector3(s, 1, s)
    }
}

/// Green skin, bug eyes on top that look where you look, a tongue that shoots out, and a fly.
final class FroggyFilter: FaceFilter {
    init() { super.init(id: "froggy", name: "Froggy", icon: "🐸") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.faceMesh(device: device,
                                         material: Parts.material(UIColor(red: 0.45, green: 0.8, blue: 0.3, alpha: 1))))
        let green = Parts.material(UIColor(red: 0.4, green: 0.75, blue: 0.28, alpha: 1))
        let white = Parts.material(.white, shiny: true)
        let black = Parts.material(.black, shiny: true)

        for side: Float in [-1, 1] {
            let bump = Parts.ball(0.026, green, at: SCNVector3(side * 0.036, 0.078, 0.03))
            let eyeball = Parts.ball(0.022, white, at: SCNVector3(0, 0.006, 0.008))
            let pupil = Parts.ball(0.01, black, at: SCNVector3(0, 0, 0.018))
            pupil.name = "pupil"
            eyeball.addChildNode(pupil)
            bump.addChildNode(eyeball)
            root.addChildNode(bump)
        }

        let tongue = Parts.node(SCNCapsule(capRadius: 0.008, height: 0.1),
                                Parts.material(UIColor(red: 1, green: 0.3, blue: 0.4, alpha: 1), shiny: true),
                                at: FaceSpot.mouth)
        tongue.name = "tongue"
        tongue.pivot = SCNMatrix4MakeTranslation(0, -0.05, 0)  // grow from its base
        tongue.eulerAngles.x = .pi / 2  // and point it at the camera
        tongue.isHidden = true
        root.addChildNode(tongue)

        let orbit = SCNNode()
        orbit.position = SCNVector3(0, 0.03, 0)
        let fly = Emoji.sticker("🪰", width: 0.025, at: SCNVector3(0.12, 0, 0))
        fly.constraints = [SCNBillboardConstraint()]
        orbit.addChildNode(fly)
        orbit.spin(y: 3)
        root.addChildNode(orbit)
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let look = face.lookAtPoint
        let length = max(0.001, (look.x * look.x + look.y * look.y).squareRoot())
        let reach = min(length * 4, 1) * 0.008
        node.enumerateChildNodes { child, _ in
            if child.name == "pupil" {
                child.position = SCNVector3(look.x / length * reach, look.y / length * reach, 0.018)
            }
        }
        let open = face.mouthOpen
        if let tongue = node.child("tongue") {
            tongue.isHidden = open < 0.35
            tongue.scale = SCNVector3(1, 0.4 + open * 1.6, 1)
        }
    }
}
