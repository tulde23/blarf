import ARKit
import SceneKit
import UIKit

/// A green, queasy face. Open your mouth and it all comes up: a chunky green stream.
final class PukeyFilter: FaceFilter {
    init() { super.init(id: "pukey", name: "Pukey", icon: "🤮") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let green = SCNMaterial()
        green.lightingModel = .constant
        green.diffuse.contents = UIColor(red: 0.45, green: 0.8, blue: 0.2, alpha: 1)
        green.transparency = 0.38
        green.writesToDepthBuffer = false
        root.addChildNode(Parts.faceMesh(device: device, material: green))

        let mouth = SCNNode()
        mouth.name = "mouth"
        mouth.position = FaceSpot.mouth
        let colors = [UIColor(red: 0.55, green: 0.78, blue: 0.15, alpha: 1), UIColor(red: 0.75, green: 0.8, blue: 0.25, alpha: 1),
                      UIColor(red: 0.4, green: 0.62, blue: 0.12, alpha: 1)]
        for (i, color) in colors.enumerated() {
            let across = Float(i) - 1
            let stream = Particles.system(size: 0.007, life: 1.1, speed: 0.32, direction: SCNVector3(across * 0.12, -0.25, 1),
                                          spread: 8, gravity: -1.4, color: color, shape: SCNSphere(radius: 0.005))
            stream.propertyControllers = nil
            mouth.addChildNode(Particles.emitter("stream\(i)", at: SCNVector3(across * 0.006, 0, 0), stream))
        }
        let chunks = Particles.system(image: Self.chunk, size: 0.011, life: 1.1, speed: 0.3, direction: SCNVector3(0, -0.25, 1),
                                      spread: 14, gravity: -1.4, spin: true, shape: SCNSphere(radius: 0.006))
        chunks.propertyControllers = nil
        mouth.addChildNode(Particles.emitter("chunks", at: SCNVector3Zero, chunks))
        root.addChildNode(mouth)
        return root
    }

    override func update(node: SCNNode, face: Face) {
        guard let mouth = node.child("mouth") else { return }
        let open = face.mouthOpen
        mouth.position.y = FaceSpot.mouth.y - open * 0.02
        let rate = open > 0.3 ? CGFloat(60 + 140 * open) : 0
        for i in 0..<3 { mouth.child("stream\(i)")?.emit(rate) }
        mouth.child("chunks")?.emit(rate * 0.25)
    }

    /// A lumpy yellow-green blob.
    private static let chunk: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 48, height: 48)).image { ctx in
        UIColor(red: 0.85, green: 0.82, blue: 0.3, alpha: 1).setFill()
        for (x, y, r) in [(24.0, 24.0, 14.0), (14.0, 20.0, 9.0), (32.0, 30.0, 10.0), (22.0, 34.0, 8.0)] {
            ctx.cgContext.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
    }
}

/// Flies buzz round your head. Open your mouth and out come the poops.
final class PoopMouthFilter: FaceFilter {
    init() { super.init(id: "poop", name: "Poop Mouth", icon: "💩") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let poops = Particles.system(image: Emoji.image("💩"), size: 0.022, life: 1.3, speed: 0.28,
                                     direction: SCNVector3(0, -0.15, 1), spread: 20, gravity: -1.1, spin: true,
                                     shape: SCNSphere(radius: 0.006))
        poops.propertyControllers = nil
        let mouth = Particles.emitter("mouth", at: FaceSpot.mouth, poops)
        root.addChildNode(mouth)

        let orbit = SCNNode()
        orbit.position = SCNVector3(0, 0.03, 0)
        for i in 0..<3 {
            let angle = Float(i) / 3 * 2 * .pi
            let fly = Emoji.sticker("🪰", width: 0.018, at: SCNVector3(sin(angle) * 0.12, Float(i) * 0.025 - 0.01, cos(angle) * 0.12))
            fly.constraints = [SCNBillboardConstraint()]
            fly.bob(by: 0.015, seconds: 0.5 + Double(i) * 0.15)
            orbit.addChildNode(fly)
        }
        orbit.spin(y: 2.5)
        root.addChildNode(orbit)
        return root
    }

    override func update(node: SCNNode, face: Face) {
        guard let mouth = node.child("mouth") else { return }
        let open = face.mouthOpen
        mouth.position.y = FaceSpot.mouth.y - open * 0.02
        mouth.emit(open > 0.3 ? CGFloat(6 + 14 * open) : 0)
    }
}

/// Bunny teeth and a carrot. Every chomp (open, then shut) bites a piece off; when it's gone, a
/// new one pops in.
final class CarrotFilter: FaceFilter {
    init() { super.init(id: "carrot", name: "Carrot", icon: "🥕") }

    private static let bites = 5
    private static let fullLength: Float = 0.075

    // Render thread only.
    private var eaten = 0
    private var wasOpen = false
    private var crumbsUntil = 0.0

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let tooth = Parts.material(UIColor(white: 0.98, alpha: 1), shiny: true)
        for side: Float in [-1, 1] {
            root.addChildNode(Parts.node(SCNBox(width: 0.0062, height: 0.0095, length: 0.002, chamferRadius: 0.001), tooth,
                                         at: SCNVector3(side * 0.0034, FaceSpot.mouth.y - 0.003, FaceSpot.mouth.z + 0.004)))
        }

        // The carrot sticks out of the corner of the mouth, thin end in the mouth.
        let mouth = SCNNode()
        mouth.name = "mouth"
        mouth.position = SCNVector3(0.006, FaceSpot.mouth.y, FaceSpot.mouth.z)
        let carrot = SCNNode()
        carrot.name = "carrot"
        // Its +y runs out of the mouth: mostly sideways, a bit down and toward the camera.
        carrot.simdOrientation = simd_quatf(from: SIMD3(0, 1, 0), to: simd_normalize(SIMD3<Float>(0.8, -0.35, 0.5)))
        let body = Parts.node(SCNCone(topRadius: 0.0085, bottomRadius: 0.0035, height: 1),
                              Parts.material(UIColor(red: 1, green: 0.5, blue: 0.1, alpha: 1)), at: SCNVector3(0, 0.5, 0))
        let stick = SCNNode()
        stick.name = "stick"
        stick.addChildNode(body)
        carrot.addChildNode(stick)
        let leaves = SCNNode()
        leaves.name = "leaves"
        let leaf = Parts.material(UIColor(red: 0.25, green: 0.7, blue: 0.2, alpha: 1))
        for (k, tilt) in [Float(-0.45), 0, 0.45].enumerated() {
            let l = Parts.cone(radius: 0.003, height: k == 1 ? 0.03 : 0.024, leaf)
            l.eulerAngles.z = tilt
            leaves.addChildNode(l)
        }
        carrot.addChildNode(leaves)
        mouth.addChildNode(carrot)

        let crumbs = Particles.system(size: 0.004, life: 0.7, speed: 0.15, direction: SCNVector3(0, 0.3, 1), spread: 70,
                                      gravity: -0.9, color: UIColor(red: 1, green: 0.55, blue: 0.15, alpha: 1),
                                      shape: SCNSphere(radius: 0.006))
        mouth.addChildNode(Particles.emitter("crumbs", at: SCNVector3Zero, crumbs))
        root.addChildNode(mouth)
        eaten = 0
        return root
    }

    override func update(node: SCNNode, face: Face) {
        guard let mouth = node.child("mouth") else { return }
        let open = face.mouthOpen
        mouth.position.y = FaceSpot.mouth.y - open * 0.012
        let now = CACurrentMediaTime()
        if open > 0.35 {
            wasOpen = true
        } else if wasOpen, open < 0.15 {
            wasOpen = false
            eaten += 1
            if eaten > Self.bites { eaten = 0 }  // a fresh carrot
            crumbsUntil = now + 0.18
        }
        mouth.child("crumbs")?.emit(now < crumbsUntil && eaten > 0 ? 400 : 0)
        let length = Self.fullLength * (1 - Float(eaten) / Float(Self.bites + 1))
        node.child("stick")?.scale = SCNVector3(1, length, 1)
        node.child("leaves")?.position = SCNVector3(0, length, 0)
    }
}

/// Your own lips, made thin or huge by the slider (a funhouse warp, like Big Ears). Pucker up to
/// blow kisses.
final class LipsFilter: WarpFilter {
    init() { super.init(id: "lips", name: "Lips", icon: "💋") }

    override func spots(face: Face) -> [Spot] {
        let drop = face.mouthOpen * 0.02  // the lower lip goes down with the jaw
        return [Spot(at: SCNVector3(0, FaceSpot.mouth.y + 0.008, FaceSpot.mouth.z + 0.006), radius: 0.029, strength: 0.82),
                Spot(at: SCNVector3(0, FaceSpot.mouth.y - 0.008 - drop, FaceSpot.mouth.z + 0.004), radius: 0.031, strength: 0.82)]
    }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        let kisses = Particles.system(image: Emoji.image("💋"), size: 0.013, life: 1.4, speed: 0.14,
                                      direction: SCNVector3(0, 0.5, 1), spread: 25, gravity: 0.05, shape: SCNSphere(radius: 0.004))
        root.addChildNode(Particles.emitter("kisses", at: SCNVector3(0, FaceSpot.mouth.y, FaceSpot.mouth.z + 0.01), kisses))
        return root
    }

    override func update(node: SCNNode, face: Face) {
        node.child("kisses")?.emit(face.pucker > 0.45 ? 4 : 0)
    }
}
