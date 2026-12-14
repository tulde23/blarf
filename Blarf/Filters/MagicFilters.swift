import ARKit
import SceneKit

/// A pearly horn, rosy cheeks, and sparkles that pour off the horn when you smile.
final class UnicornFilter: FaceFilter {
    init() { super.init(id: "unicorn", name: "Unicorn", icon: "🦄") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let horn = SCNNode()
        horn.position = SCNVector3(0, 0.1, 0.05)
        horn.eulerAngles.x = 0.35
        horn.addChildNode(Parts.cone(radius: 0.011, height: 0.075,
            Parts.material(UIColor(red: 1, green: 0.93, blue: 0.97, alpha: 1), shiny: true,
                           glow: UIColor(red: 0.25, green: 0.15, blue: 0.25, alpha: 1))))
        let goldRing = Parts.material(UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1), shiny: true)
        for i in 0..<4 {
            let height = 0.012 + Float(i) * 0.015
            let radius = CGFloat(0.011 * (1 - height / 0.075))
            horn.addChildNode(Parts.node(SCNTorus(ringRadius: radius, pipeRadius: 0.0012), goldRing,
                                         at: SCNVector3(0, height, 0)))
        }
        horn.addChildNode(Particles.emitter("sparkles", at: SCNVector3(0, 0.075, 0),
            Particles.system(image: Emoji.image("✨"), size: 0.012, life: 1.4, speed: 0.08,
                             direction: SCNVector3(0, 1, 0.3), spread: 60, gravity: -0.05, spin: true),
            Particles.system(image: Emoji.image("⭐️"), size: 0.008, life: 1.4, speed: 0.06,
                             direction: SCNVector3(0, 1, 0.3), spread: 70, gravity: -0.05, spin: true)))
        root.addChildNode(horn)

        let blush = Parts.material(UIColor(red: 1, green: 0.45, blue: 0.65, alpha: 1))
        blush.transparency = 0.45
        for side: Float in [-1, 1] {
            let cheek = Parts.ball(0.013, blush, at: SCNVector3(side * 0.045, -0.015, 0.055))
            cheek.scale = SCNVector3(1.2, 0.8, 0.3)
            root.addChildNode(cheek)
        }
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        node.child("sparkles")?.emit(CGFloat(3 + 50 * face.smile))
    }
}

/// Little red horns, a red glow, and fire off the horns when you frown.
final class DevilFilter: FaceFilter {
    init() { super.init(id: "devil", name: "Devil", icon: "😈") }

    private let tint: SCNMaterial = {
        let m = Parts.material(UIColor(red: 0.9, green: 0.05, blue: 0.1, alpha: 1))
        m.transparency = 0.3
        return m
    }()

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        root.addChildNode(Parts.faceMesh(device: device, material: tint))

        let red = Parts.material(UIColor(red: 0.85, green: 0.05, blue: 0.1, alpha: 1), shiny: true)
        for side: Float in [-1, 1] {
            let horn = SCNNode()
            horn.position = SCNVector3(side * 0.038, 0.095, 0.035)
            horn.eulerAngles = SCNVector3(0.2, 0, -side * 0.45)
            horn.addChildNode(Parts.cone(radius: 0.01, height: 0.04, red))
            horn.addChildNode(Particles.emitter("fire", at: SCNVector3(0, 0.04, 0),
                Particles.system(image: Emoji.image("🔥"), size: 0.014, life: 0.8, speed: 0.06,
                                 direction: SCNVector3(0, 1, 0), spread: 25, gravity: 0.15)))
            root.addChildNode(horn)
        }
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let angry = face.browsDown
        tint.transparency = CGFloat(0.2 + angry * 0.45)
        node.enumerateChildNodes { child, _ in
            if child.name == "fire" { child.emit(angry > 0.3 ? 30 : 0) }
        }
    }
}

/// A floating halo, flapping wings, and sparkles when you smile.
final class AngelFilter: FaceFilter {
    init() { super.init(id: "angel", name: "Angel", icon: "😇") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let halo = Parts.node(SCNTorus(ringRadius: 0.055, pipeRadius: 0.006),
                              Parts.material(UIColor(red: 1, green: 0.88, blue: 0.4, alpha: 1), shiny: true,
                                             glow: UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1)),
                              at: SCNVector3(0, 0.15, -0.005))
        halo.bob(by: 0.008, seconds: 1.6)
        root.addChildNode(halo)

        let feathers = Parts.material(.white)
        for side: Float in [-1, 1] {
            let hinge = SCNNode()
            hinge.position = SCNVector3(side * 0.06, 0.0, -0.06)
            let wing = Parts.ball(0.05, feathers, at: SCNVector3(side * 0.045, 0.015, 0))
            wing.scale = SCNVector3(1, 0.55, 0.15)
            wing.eulerAngles.z = side * 0.5
            hinge.addChildNode(wing)
            let flap = SCNAction.rotateBy(x: 0, y: CGFloat(side) * 0.5, z: 0, duration: 0.35)
            flap.timingMode = .easeInEaseOut
            hinge.runAction(.repeatForever(.sequence([flap, flap.reversed()])))
            root.addChildNode(hinge)
        }

        root.addChildNode(Particles.emitter("sparkles", at: SCNVector3(0, 0.15, 0),
            Particles.system(image: Emoji.image("✨"), size: 0.01, life: 1.2, speed: 0.03,
                             direction: SCNVector3(0, -1, 0), spread: 60, gravity: -0.03, spin: true,
                             shape: SCNTorus(ringRadius: 0.055, pipeRadius: 0.005))))
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        node.child("sparkles")?.emit(CGFloat(2 + 40 * face.smile))
    }
}

/// Dragon horns, and fire when you open your mouth.
final class DragonFilter: FaceFilter {
    init() { super.init(id: "dragon", name: "Dragon", icon: "🐲") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let horn = Parts.material(UIColor(red: 0.95, green: 0.85, blue: 0.55, alpha: 1), shiny: true)
        let scale = Parts.material(UIColor(red: 0.2, green: 0.65, blue: 0.35, alpha: 1), shiny: true)
        for side: Float in [-1, 1] {
            let base = SCNNode()
            base.position = SCNVector3(side * 0.05, 0.09, 0.0)
            base.eulerAngles = SCNVector3(-0.5, 0, -side * 0.3)
            base.addChildNode(Parts.cone(radius: 0.012, height: 0.06, horn))
            root.addChildNode(base)
        }
        for i in 0..<5 {  // spikes down the middle of the head
            let spike = SCNNode()
            let angle = 0.35 + Float(i) * 0.3
            spike.position = SCNVector3(0, sin(angle) * 0.1 + 0.01, cos(angle) * 0.09 - 0.02)
            spike.eulerAngles.x = .pi / 2 - angle
            spike.addChildNode(Parts.cone(radius: 0.008, height: 0.02, scale))
            root.addChildNode(spike)
        }

        let fire = Particles.system(size: 0.012, life: 0.9, speed: 0.4, direction: SCNVector3(0, -0.1, 1),
                                    spread: 15, gravity: 0.3)
        let flame = CAKeyframeAnimation()
        let colors: [UIColor] = [.white, .yellow, .orange, .red, UIColor(white: 0.3, alpha: 1)]
        flame.values = colors as [Any]
        flame.keyTimes = [0, 0.1, 0.35, 0.65, 1]
        flame.duration = 1
        fire.propertyControllers?[.color] = SCNParticlePropertyController(animation: flame)
        root.addChildNode(Particles.emitter("fire", at: FaceSpot.mouth, fire))
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let open = face.mouthOpen
        node.child("fire")?.emit(open > 0.3 ? CGFloat(400 + 800 * open) : 0)
    }
}
