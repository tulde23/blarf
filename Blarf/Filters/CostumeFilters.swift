import ARKit
import SceneKit

private let rainbow: [UIColor] = [
    UIColor(red: 1, green: 0.3, blue: 0.43, alpha: 1), UIColor(red: 1, green: 0.55, blue: 0.26, alpha: 1),
    UIColor(red: 1, green: 0.82, blue: 0.25, alpha: 1), UIColor(red: 0.24, green: 0.81, blue: 0.57, alpha: 1),
    UIColor(red: 0.3, green: 0.62, blue: 1, alpha: 1), UIColor(red: 0.61, green: 0.36, blue: 0.9, alpha: 1),
]
private let gold = UIColor(red: 1, green: 0.8, blue: 0.2, alpha: 1)

/// A rainbow wig and a red nose that honks bigger when you open your mouth.
final class ClownFilter: FaceFilter {
    init() { super.init(id: "clown", name: "Clown", icon: "🤡") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let nose = Parts.ball(0.018, Parts.material(.red, shiny: true),
                              at: SCNVector3(0, -0.004, 0.08))
        nose.name = "nose"
        root.addChildNode(nose)

        for i in 0..<13 {
            let angle = Float.pi * (0.08 + 0.84 * Float(i) / 12)
            let puff = Parts.ball(0.03, Parts.material(rainbow[i % rainbow.count]),
                                  at: SCNVector3(cos(angle) * 0.095, sin(angle) * 0.075 + 0.045, -0.015))
            root.addChildNode(puff)
        }
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let s = 1 + face.mouthOpen * 0.8
        node.child("nose")?.scale = SCNVector3(s, s, s)
    }
}

/// Top hat, curly mustache that lifts when you smile, and a monocle that drops when you're surprised.
final class FancyFilter: FaceFilter {
    init() { super.init(id: "fancy", name: "Fancy", icon: "🎩") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let hat = Parts.topHat(UIColor(white: 0.08, alpha: 1), band: UIColor(red: 0.8, green: 0.1, blue: 0.2, alpha: 1))
        hat.position = SCNVector3(0, 0.108, -0.008)
        hat.eulerAngles.z = 0.12
        root.addChildNode(hat)

        let brown = Parts.material(UIColor(red: 0.25, green: 0.15, blue: 0.08, alpha: 1))
        let stache = SCNNode()
        stache.name = "stache"
        stache.position = SCNVector3(0, -0.028, 0.07)
        for side: Float in [-1, 1] {
            let half = Parts.node(SCNCapsule(capRadius: 0.006, height: 0.045), brown, at: SCNVector3(side * 0.018, 0, 0))
            half.eulerAngles.z = side * (.pi / 2 - 0.3)
            stache.addChildNode(half)
            let curl = Parts.node(SCNTorus(ringRadius: 0.007, pipeRadius: 0.0035), brown, at: SCNVector3(side * 0.04, 0.007, 0))
            curl.eulerAngles.x = .pi / 2
            stache.addChildNode(curl)
        }
        root.addChildNode(stache)

        let monocle = SCNNode()
        monocle.name = "monocle"
        let ring = Parts.node(SCNTorus(ringRadius: 0.018, pipeRadius: 0.0018), Parts.material(gold, shiny: true), at: SCNVector3(0, 0, 0))
        ring.eulerAngles.x = .pi / 2
        let glass = Parts.material(UIColor(red: 0.8, green: 0.9, blue: 1, alpha: 1), shiny: true)
        glass.transparency = 0.3
        let lens = Parts.node(SCNCylinder(radius: 0.017, height: 0.001), glass, at: SCNVector3(0, 0, 0))
        lens.eulerAngles.x = .pi / 2
        monocle.addChildNode(ring)
        monocle.addChildNode(lens)
        monocle.addChildNode(Parts.node(SCNCylinder(radius: 0.0007, height: 0.07), Parts.material(gold),
                                        at: SCNVector3(0.012, -0.05, -0.005)))
        root.addChildNode(monocle)
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        node.child("stache")?.position.y = -0.028 + face.smile * 0.006
        if let monocle = node.child("monocle") {
            let eye = face.eye(left: false)
            monocle.position = SCNVector3(eye.x, eye.y - face.browsUp * 0.05, eye.z + 0.022)
        }
    }
}

/// Polka-dot bandana, gold earring, and an eye patch that flips up when you raise your eyebrows.
final class PirateFilter: FaceFilter {
    init() { super.init(id: "pirate", name: "Pirate", icon: "🏴‍☠️") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let cloth = Parts.textured(Parts.dots(UIColor(red: 0.85, green: 0.1, blue: 0.15, alpha: 1), dot: .white))
        let bandana = Parts.ball(0.092, cloth, at: SCNVector3(0, 0.062, -0.012))
        bandana.scale = SCNVector3(1, 0.62, 1)
        root.addChildNode(bandana)
        for tilt: Float in [-0.5, 0.4] {
            let tail = Parts.node(SCNCapsule(capRadius: 0.009, height: 0.05), cloth, at: SCNVector3(-0.07, 0.04, -0.06))
            tail.eulerAngles.z = tilt
            root.addChildNode(tail)
        }

        let black = Parts.material(UIColor(white: 0.05, alpha: 1))
        let hinge = SCNNode()  // at the top edge of the patch, so it flips up
        hinge.name = "patch"
        let patch = Parts.node(SCNCylinder(radius: 0.02, height: 0.003), black, at: SCNVector3(0, -0.02, 0))
        patch.eulerAngles.x = .pi / 2
        hinge.addChildNode(patch)
        root.addChildNode(hinge)
        let strap = Parts.node(SCNBox(width: 0.15, height: 0.004, length: 0.002, chamferRadius: 0), black,
                               at: SCNVector3(0.01, 0.055, 0.058))
        strap.eulerAngles.z = -0.35
        root.addChildNode(strap)

        let earring = Parts.node(SCNTorus(ringRadius: 0.011, pipeRadius: 0.002), Parts.material(gold, shiny: true),
                                 at: SCNVector3(-0.077, -0.03, -0.005))
        earring.eulerAngles.z = .pi / 2
        root.addChildNode(earring)
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        guard let hinge = node.child("patch") else { return }
        let eye = face.eye(left: true)
        hinge.position = SCNVector3(eye.x, eye.y + 0.02, eye.z + 0.02)
        hinge.eulerAngles.x = -min(1, face.browsUp * 1.5) * 1.6
    }
}

/// A gold crown with gems, sparkling more the more you smile.
final class RoyalFilter: FaceFilter {
    init() { super.init(id: "royal", name: "Royal", icon: "👑") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let metal = Parts.material(gold, shiny: true, glow: UIColor(red: 0.3, green: 0.2, blue: 0, alpha: 1))

        let crown = SCNNode()
        crown.position = SCNVector3(0, 0.112, -0.012)
        crown.eulerAngles.x = -0.15
        crown.addChildNode(Parts.node(SCNTube(innerRadius: 0.064, outerRadius: 0.068, height: 0.022), metal, at: SCNVector3(0, 0, 0)))
        for i in 0..<8 {
            let angle = Float(i) / 8 * .pi * 2
            let point = Parts.node(SCNPyramid(width: 0.018, height: 0.03, length: 0.005), metal,
                                   at: SCNVector3(sin(angle) * 0.066, 0.011, cos(angle) * 0.066))
            point.eulerAngles.y = angle
            crown.addChildNode(point)
        }
        let gems: [UIColor] = [.systemRed, .systemBlue, .systemGreen, .systemBlue, .systemRed]
        for (i, color) in gems.enumerated() {
            let angle = (Float(i) - 2) * 0.3
            crown.addChildNode(Parts.ball(0.005, Parts.material(color, shiny: true),
                                          at: SCNVector3(sin(angle) * 0.069, 0, cos(angle) * 0.069)))
        }
        root.addChildNode(crown)

        root.addChildNode(Particles.emitter("sparkles", at: SCNVector3(0, 0.13, 0),
            Particles.system(image: Emoji.image("✨"), size: 0.012, life: 1.2, speed: 0.04,
                             direction: SCNVector3(0, 1, 0), spread: 90, gravity: 0.02, spin: true,
                             shape: SCNBox(width: 0.14, height: 0.02, length: 0.1, chamferRadius: 0))))
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        node.child("sparkles")?.emit(CGFloat(4 + 40 * face.smile))
    }
}

/// Shiny metal skin, bolts, and an antenna bulb that lights up when you blink.
final class RobotFilter: FaceFilter {
    init() { super.init(id: "robot", name: "Robot", icon: "🤖") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        let steel = Parts.material(UIColor(red: 0.72, green: 0.76, blue: 0.82, alpha: 1), shiny: true)
        root.addChildNode(Parts.faceMesh(device: device, material: steel))

        let grey = Parts.material(UIColor(white: 0.45, alpha: 1), shiny: true)
        for side: Float in [-1, 1] {
            let bolt = Parts.node(SCNCylinder(radius: 0.009, height: 0.03), grey, at: SCNVector3(side * 0.078, 0.01, -0.005))
            bolt.eulerAngles.z = .pi / 2
            root.addChildNode(bolt)
        }
        root.addChildNode(Parts.node(SCNCylinder(radius: 0.0025, height: 0.05), grey, at: SCNVector3(0, 0.13, 0)))
        let bulb = Parts.ball(0.01, Parts.material(.red, shiny: true, glow: .red), at: SCNVector3(0, 0.16, 0))
        bulb.name = "bulb"
        root.addChildNode(bulb)
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        node.child("bulb")?.geometry?.firstMaterial?.emission.intensity = CGFloat(0.15 + face.eyesClosed * 2)
    }
}
