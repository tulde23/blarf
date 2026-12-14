import ARKit
import SceneKit

private let snowfall: SCNParticleSystem = {
    let snow = Particles.system(image: Emoji.image("❄️"), size: 0.012, life: 4, speed: 0.02,
                                direction: SCNVector3(0, -1, 0), spread: 30, gravity: -0.06, spin: true,
                                shape: SCNBox(width: 0.4, height: 0.01, length: 0.2, chamferRadius: 0))
    snow.birthRate = 25
    return snow
}()

/// Carrot nose, top hat, and snow falling.
final class SnowyFilter: FaceFilter {
    init() { super.init(id: "snowy", name: "Snowy", icon: "⛄️") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let carrot = Parts.cone(radius: 0.008, height: 0.05, Parts.material(UIColor(red: 1, green: 0.5, blue: 0.1, alpha: 1)))
        carrot.position = SCNVector3(FaceSpot.noseTip.x, FaceSpot.noseTip.y, FaceSpot.noseTip.z - 0.004)
        carrot.eulerAngles.x = .pi / 2
        root.addChildNode(carrot)

        let hat = Parts.topHat(UIColor(white: 0.08, alpha: 1), band: UIColor(red: 0.1, green: 0.55, blue: 0.3, alpha: 1))
        hat.position = SCNVector3(0, 0.108, -0.008)
        hat.eulerAngles.z = -0.1
        root.addChildNode(hat)

        root.addChildNode(Particles.emitter("snow", at: SCNVector3(0, 0.25, 0.05), snowfall.copy() as! SCNParticleSystem))
        return root
    }
}

/// Antlers, fuzzy ears, and a glowing red nose that pulses, brighter when you open your mouth.
final class ReindeerFilter: FaceFilter {
    init() { super.init(id: "reindeer", name: "Reindeer", icon: "🦌") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let antler = Parts.material(UIColor(red: 0.55, green: 0.38, blue: 0.22, alpha: 1))
        let fur = Parts.material(UIColor(red: 0.6, green: 0.4, blue: 0.25, alpha: 1))

        for side: Float in [-1, 1] {
            let base = SCNNode()
            base.position = SCNVector3(side * 0.045, 0.095, 0)
            base.eulerAngles.z = -side * 0.35
            base.addChildNode(Parts.node(SCNCylinder(radius: 0.004, height: 0.07), antler, at: SCNVector3(0, 0.035, 0)))
            for (height, tilt, length) in [(Float(0.03), Float(0.9), CGFloat(0.03)), (0.055, 0.7, 0.025)] {
                let branch = Parts.node(SCNCylinder(radius: 0.0035, height: length), antler,
                                        at: SCNVector3(side * Float(length) * 0.4, height + Float(length) * 0.3, 0))
                branch.eulerAngles.z = -side * tilt
                base.addChildNode(branch)
            }
            root.addChildNode(base)

            let ear = Parts.ball(0.02, fur, at: SCNVector3(side * 0.075, 0.06, -0.01))
            ear.scale = SCNVector3(0.5, 1, 0.3)
            ear.eulerAngles.z = -side * 0.9
            root.addChildNode(ear)
        }

        let nose = Parts.ball(0.016, Parts.material(.red, shiny: true, glow: .red),
                              at: SCNVector3(FaceSpot.noseTip.x, FaceSpot.noseTip.y, FaceSpot.noseTip.z + 0.004))
        nose.name = "nose"
        root.addChildNode(nose)
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let pulse = Float(0.5 + 0.5 * sin(CACurrentMediaTime() * 4))
        node.child("nose")?.geometry?.firstMaterial?.emission.intensity = CGFloat(0.2 + pulse * 0.5 + face.mouthOpen)
    }
}

/// A floppy holiday hat, a fluffy white beard that moves with your jaw, and snow.
final class HolidayFilter: FaceFilter {
    init() { super.init(id: "holiday", name: "Holiday", icon: "🎅") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let red = Parts.material(UIColor(red: 0.85, green: 0.1, blue: 0.15, alpha: 1))
        let fluff = Parts.material(.white)

        let hat = SCNNode()
        hat.position = SCNVector3(0, 0.098, -0.01)
        hat.eulerAngles.z = -0.35
        hat.addChildNode(Parts.cone(radius: 0.075, height: 0.14, red))
        hat.addChildNode(Parts.node(SCNTorus(ringRadius: 0.075, pipeRadius: 0.013), fluff, at: SCNVector3(0, 0, 0)))
        hat.addChildNode(Parts.ball(0.016, fluff, at: SCNVector3(0, 0.14, 0)))
        root.addChildNode(hat)

        let beard = SCNNode()
        beard.name = "beard"
        for i in 0..<8 {
            let angle = Float.pi * (1.1 + 0.8 * Float(i) / 7)
            beard.addChildNode(Parts.ball(0.018, fluff, at: SCNVector3(cos(angle) * 0.06, sin(angle) * 0.06 - 0.045, 0.045)))
        }
        for i in 0..<4 {
            let angle = Float.pi * (1.25 + 0.5 * Float(i) / 3)
            beard.addChildNode(Parts.ball(0.016, fluff, at: SCNVector3(cos(angle) * 0.03, sin(angle) * 0.04 - 0.075, 0.055)))
        }
        root.addChildNode(beard)

        for side: Float in [-1, 1] {
            let stache = Parts.node(SCNCapsule(capRadius: 0.008, height: 0.04), fluff, at: SCNVector3(side * 0.016, -0.027, 0.07))
            stache.eulerAngles.z = side * (.pi / 2 - 0.25)
            root.addChildNode(stache)
        }

        root.addChildNode(Particles.emitter("snow", at: SCNVector3(0, 0.25, 0.05), snowfall.copy() as! SCNParticleSystem))
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        node.child("beard")?.position.y = -face.mouthOpen * 0.02
    }
}
