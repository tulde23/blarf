import ARKit
import SceneKit

/// A glass space helmet, stars drifting behind you, and rockets when you open your mouth.
final class AstronautFilter: FaceFilter {
    init() { super.init(id: "astronaut", name: "Astronaut", icon: "🚀") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let glass = Parts.material(UIColor(red: 0.8, green: 0.9, blue: 1, alpha: 1), shiny: true)
        glass.transparency = 0.14
        glass.writesToDepthBuffer = false
        glass.fresnelExponent = 1.5
        root.addChildNode(Parts.ball(0.16, glass, at: SCNVector3(0, 0.01, 0)))

        let white = Parts.material(UIColor(white: 0.95, alpha: 1))
        let collar = Parts.node(SCNTorus(ringRadius: 0.11, pipeRadius: 0.02), white, at: SCNVector3(0, -0.135, 0))
        root.addChildNode(collar)
        root.addChildNode(Parts.node(SCNCylinder(radius: 0.003, height: 0.04), white, at: SCNVector3(0.06, 0.18, 0)))
        root.addChildNode(Parts.ball(0.009, Parts.material(.systemRed, glow: .systemRed), at: SCNVector3(0.06, 0.2, 0)))

        root.addChildNode(Particles.emitter("stars", at: SCNVector3(0, 0.02, -0.15),
            Particles.system(image: Emoji.image("✨"), size: 0.025, life: 3, speed: 0.01, direction: SCNVector3(0, 1, 0),
                             spread: 180, gravity: 0, shape: SCNBox(width: 0.45, height: 0.35, length: 0.02, chamferRadius: 0)),
            Particles.system(image: Emoji.image("⭐️"), size: 0.02, life: 3, speed: 0.01, direction: SCNVector3(0, 1, 0),
                             spread: 180, gravity: 0, shape: SCNBox(width: 0.45, height: 0.35, length: 0.02, chamferRadius: 0))))
        root.child("stars")?.emit(4)

        root.addChildNode(Particles.emitter("rockets", at: FaceSpot.mouth,
            Particles.system(image: Emoji.image("🚀"), size: 0.035, life: 1.4, speed: 0.22,
                             direction: SCNVector3(0.4, 1, 0.6), spread: 25, gravity: 0)))
        return root
    }

    override func update(node: SCNNode, face: Face) {
        node.child("rockets")?.emit(face.mouthOpen > 0.4 ? 4 : 0)
    }
}

/// A starry wizard hat with a sparkling tip, and a long beard that moves with your jaw.
/// Open your mouth to cast a spell.
final class WizardFilter: FaceFilter {
    init() { super.init(id: "wizard", name: "Wizard", icon: "🧙") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let starry = Parts.textured(Self.stars)
        let hat = SCNNode()
        hat.position = SCNVector3(0, 0.085, -0.01)
        hat.eulerAngles.z = -0.15
        hat.addChildNode(Parts.node(SCNCylinder(radius: 0.11, height: 0.005), starry, at: SCNVector3(0, 0, 0)))
        let cone = Parts.cone(radius: 0.068, height: 0.17, starry)
        hat.addChildNode(cone)
        hat.addChildNode(Particles.emitter("tip", at: SCNVector3(0, 0.17, 0),
            Particles.system(image: Emoji.image("✨"), size: 0.018, life: 1.2, speed: 0.04,
                             direction: SCNVector3(0, 1, 0), spread: 90, gravity: -0.03)))
        root.addChildNode(hat)
        root.child("tip")?.emit(6)

        // The beard hangs from the chin, pointing down, and drops when the jaw opens.
        let white = Parts.material(UIColor(white: 0.97, alpha: 1), glow: UIColor(white: 0.25, alpha: 1))
        let beard = Parts.cone(radius: 0.055, height: 0.12, white)
        beard.eulerAngles.z = .pi
        beard.name = "beard"
        beard.position = SCNVector3(0, -0.07, 0.035)
        root.addChildNode(beard)
        for side: Float in [-1, 1] {
            let tash = Parts.ball(0.012, white, at: SCNVector3(side * 0.017, -0.03, 0.068))
            tash.scale = SCNVector3(1.6, 0.7, 0.8)
            tash.eulerAngles.z = side * -0.3
            root.addChildNode(tash)
        }

        root.addChildNode(Particles.emitter("spell", at: FaceSpot.mouth,
            Particles.system(image: Emoji.image("✨"), size: 0.025, life: 1.3, speed: 0.2,
                             direction: SCNVector3(0, 0.3, 1), spread: 35, gravity: 0, spin: true),
            Particles.system(image: Emoji.image("🌟"), size: 0.022, life: 1.3, speed: 0.18,
                             direction: SCNVector3(0, 0.3, 1), spread: 35, gravity: 0, spin: true)))
        return root
    }

    override func update(node: SCNNode, face: Face) {
        node.child("beard")?.position = SCNVector3(0, -0.07 - face.mouthOpen * 0.03, 0.035)
        node.child("spell")?.emit(face.mouthOpen > 0.35 ? 18 : 0)
    }

    /// Navy with little yellow stars.
    private static let stars: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 256, height: 256)).image { ctx in
        UIColor(red: 0.16, green: 0.15, blue: 0.45, alpha: 1).setFill()
        ctx.fill(CGRect(x: 0, y: 0, width: 256, height: 256))
        let star = NSAttributedString(string: "★", attributes: [
            .font: UIFont.systemFont(ofSize: 30), .foregroundColor: UIColor(red: 1, green: 0.85, blue: 0.2, alpha: 1),
        ])
        for (x, y) in [(20, 20), (120, 40), (200, 10), (60, 110), (170, 120), (30, 190), (110, 200), (210, 190)] {
            star.draw(at: CGPoint(x: x, y: y))
        }
    }
}

/// Your face in the middle of a sunflower, with a bee buzzing round. Smile and the petals open
/// up and butterflies come out.
final class FlowerFilter: FaceFilter {
    init() { super.init(id: "flower", name: "Flower", icon: "🌻") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let petals = SCNNode()
        petals.name = "petals"
        petals.position = SCNVector3(0, 0.005, -0.02)
        petals.scale = SCNVector3(1, 1.15, 1)  // faces are taller than wide
        for (layer, color, count, reach) in [(0, UIColor(red: 1, green: 0.6, blue: 0.1, alpha: 1), 12, Float(0.112)),
                                             (1, UIColor(red: 1, green: 0.82, blue: 0.15, alpha: 1), 14, Float(0.1))] {
            let m = Parts.material(color)
            for i in 0..<count {
                let pivot = SCNNode()
                pivot.eulerAngles.z = (Float(i) + Float(layer) * 0.5) / Float(count) * 2 * .pi
                let petal = Parts.ball(0.03, m, at: SCNVector3(0, reach, Float(layer) * 0.004))
                petal.scale = SCNVector3(0.42, 1, 0.12)
                pivot.addChildNode(petal)
                petals.addChildNode(pivot)
            }
        }
        let wobble = SCNAction.rotateBy(x: 0, y: 0, z: 0.12, duration: 1.6)
        wobble.timingMode = .easeInEaseOut
        petals.runAction(.repeatForever(.sequence([wobble, wobble.reversed()])))
        root.addChildNode(petals)

        let orbit = SCNNode()
        orbit.position = SCNVector3(0, 0.03, -0.02)
        let bee = Emoji.sticker("🐝", width: 0.035, at: SCNVector3(0.15, 0, 0))
        bee.constraints = [SCNBillboardConstraint()]
        bee.bob(by: 0.015, seconds: 0.6)
        orbit.addChildNode(bee)
        orbit.spin(y: 4)
        root.addChildNode(orbit)

        root.addChildNode(Particles.emitter("butterflies", at: SCNVector3(0, 0, 0),
            Particles.system(image: Emoji.image("🦋"), size: 0.03, life: 2.5, speed: 0.06,
                             direction: SCNVector3(0, 1, 0.3), spread: 70, gravity: 0.02,
                             shape: SCNBox(width: 0.2, height: 0.16, length: 0.02, chamferRadius: 0))))
        return root
    }

    override func update(node: SCNNode, face: Face) {
        let open = 1 + face.smile * 0.18
        node.child("petals")?.scale = SCNVector3(open, open * 1.15, 1)
        node.child("butterflies")?.emit(face.smile > 0.4 ? 3 : 0)
    }
}
