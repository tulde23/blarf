import ARKit
import SceneKit
import simd

/// Giant googly eyes whose pupils slosh around when you move your head, and squint when you blink.
final class GooglyFilter: FaceFilter {
    init() { super.init(id: "googly", name: "Googly", icon: "👀") }

    // The pupils' springy wobble. Render thread only.
    private var offset = [SIMD2<Float>](repeating: .zero, count: 2)
    private var velocity = [SIMD2<Float>](repeating: .zero, count: 2)
    private var lastPosition: SIMD3<Float>?
    private let reach: Float = 0.011

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        let white = Parts.material(.white, shiny: true)
        let black = Parts.material(UIColor(white: 0.05, alpha: 1), shiny: true)
        for i in 0..<2 {
            let eye = SCNNode()
            eye.name = "eye\(i)"
            let disc = Parts.node(SCNCylinder(radius: 0.022, height: 0.004), white, at: SCNVector3(0, 0, 0))
            disc.eulerAngles.x = .pi / 2
            let rim = Parts.node(SCNTorus(ringRadius: 0.022, pipeRadius: 0.0016), black, at: SCNVector3(0, 0, 0))
            rim.eulerAngles.x = .pi / 2
            let pupil = Parts.ball(0.009, black, at: SCNVector3(0, 0, 0.003))
            pupil.scale = SCNVector3(1, 1, 0.4)
            pupil.name = "pupil\(i)"
            eye.addChildNode(disc)
            eye.addChildNode(rim)
            eye.addChildNode(pupil)
            root.addChildNode(eye)
        }
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        // Which way is down, seen from the face; and how far the head just moved.
        let toFace = simd_inverse(face.transform)
        let down = toFace * SIMD4<Float>(0, -1, 0, 0)
        let position = SIMD3<Float>(face.transform.columns.3.x, face.transform.columns.3.y, face.transform.columns.3.z)
        var shake = SIMD2<Float>.zero
        if let last = lastPosition {
            let moved = toFace * SIMD4<Float>(position - last, 0)
            shake = SIMD2(moved.x, moved.y)
        }
        lastPosition = position

        let target = SIMD2(down.x, down.y) * reach
        for i in 0..<2 {
            velocity[i] += (target - offset[i]) * 0.25 - shake * 3
            velocity[i] *= 0.8
            offset[i] += velocity[i]
            let length = simd_length(offset[i])
            if length > reach { offset[i] *= reach / length }

            guard let eye = node.child("eye\(i)") else { continue }
            let center = face.eye(left: i == 0)
            eye.position = SCNVector3(center.x, center.y, center.z + 0.026)
            eye.scale = SCNVector3(1, 1 - face.amount(i == 0 ? .eyeBlinkLeft : .eyeBlinkRight) * 0.8, 1)
            node.child("pupil\(i)")?.position = SCNVector3(offset[i].x, offset[i].y, 0.003)
        }
    }
}

/// Big fish lips that pucker, and bubbles when you puff your cheeks or pucker up.
final class FishyFilter: FaceFilter {
    init() { super.init(id: "fishy", name: "Fishy", icon: "🐠") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let lips = Parts.node(SCNTorus(ringRadius: 0.016, pipeRadius: 0.007),
                              Parts.material(UIColor(red: 1, green: 0.35, blue: 0.55, alpha: 1), shiny: true),
                              at: SCNVector3(FaceSpot.mouth.x, FaceSpot.mouth.y, FaceSpot.mouth.z + 0.004))
        lips.name = "lips"
        lips.eulerAngles.x = .pi / 2
        root.addChildNode(lips)

        let fin = Parts.material(UIColor(red: 1, green: 0.55, blue: 0.2, alpha: 1))
        fin.transparency = 0.85
        for side: Float in [-1, 1] {
            let f = Parts.node(SCNPyramid(width: 0.03, height: 0.04, length: 0.004), fin, at: SCNVector3(side * 0.078, -0.01, 0))
            f.eulerAngles.z = -side * 1.3
            root.addChildNode(f)
        }

        root.addChildNode(Particles.emitter("bubbles", at: FaceSpot.mouth,
            Particles.system(image: Emoji.image("🫧"), size: 0.02, life: 2.5, speed: 0.08,
                             direction: SCNVector3(0, 0.5, 1), spread: 30, gravity: 0.12)))
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let blow = max(face.puff, face.pucker)
        let s = 1 + face.pucker * 0.6
        node.child("lips")?.scale = SCNVector3(s, s, s)
        node.child("bubbles")?.emit(blow > 0.3 ? 14 : 0)
    }
}

/// Heart cheeks, and hearts floating up when you smile.
final class LoveFilter: FaceFilter {
    init() { super.init(id: "love", name: "Love", icon: "💕") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        for side: Float in [-1, 1] {
            let heart = Emoji.sticker("💗", width: 0.025, at: SCNVector3(side * 0.05, -0.015, 0.06))
            heart.eulerAngles.z = side * 0.25
            let pulse = SCNAction.scale(to: 1.25, duration: 0.4)
            pulse.timingMode = .easeInEaseOut
            heart.runAction(.repeatForever(.sequence([pulse, .scale(to: 1, duration: 0.4)])))
            root.addChildNode(heart)
        }
        root.addChildNode(Particles.emitter("hearts", at: SCNVector3(0, 0.04, 0.02),
            Particles.system(image: Emoji.image("💖"), size: 0.02, life: 2.2, speed: 0.06,
                             direction: SCNVector3(0, 1, 0.2), spread: 40, gravity: 0.04,
                             shape: SCNBox(width: 0.18, height: 0.1, length: 0.02, chamferRadius: 0)),
            Particles.system(image: Emoji.image("💕"), size: 0.018, life: 2.2, speed: 0.05,
                             direction: SCNVector3(0, 1, 0.2), spread: 40, gravity: 0.04,
                             shape: SCNBox(width: 0.18, height: 0.1, length: 0.02, chamferRadius: 0))))
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        node.child("hearts")?.emit(CGFloat(1 + 20 * face.smile))
    }
}

/// A striped party hat, and confetti when you open your mouth.
final class PartyFilter: FaceFilter {
    init() { super.init(id: "party", name: "Party", icon: "🥳") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let hat = Parts.cone(radius: 0.045, height: 0.1,
                             Parts.textured(Parts.stripes([.systemPink, .systemYellow, .systemTeal, .systemPurple])))
        hat.position = SCNVector3(0.03, 0.105, 0)
        hat.eulerAngles.z = -0.35
        hat.addChildNode(Parts.ball(0.012, Parts.material(.systemYellow), at: SCNVector3(0, 0.1, 0)))
        root.addChildNode(hat)

        root.addChildNode(Particles.emitter("confetti", at: FaceSpot.mouth,
            Particles.system(image: Emoji.image("🎉"), size: 0.016, life: 1.6, speed: 0.35,
                             direction: SCNVector3(0, 0.7, 1), spread: 45, gravity: -0.6, spin: true),
            Particles.system(image: Emoji.image("🎊"), size: 0.016, life: 1.6, speed: 0.3,
                             direction: SCNVector3(0, 0.7, 1), spread: 50, gravity: -0.6, spin: true)))
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        node.child("confetti")?.emit(face.mouthOpen > 0.35 ? 40 : 0)
    }
}

/// A droopy nightcap, and Z's when you close your eyes or yawn.
final class SleepyFilter: FaceFilter {
    init() { super.init(id: "sleepy", name: "Sleepy", icon: "😴") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let cap = Parts.cone(radius: 0.075, height: 0.14,
                             Parts.textured(Parts.stripes([UIColor(red: 0.3, green: 0.45, blue: 0.95, alpha: 1), .white], count: 6)))
        cap.position = SCNVector3(0, 0.085, -0.01)
        cap.eulerAngles.z = -0.7
        cap.addChildNode(Parts.ball(0.016, Parts.material(.white), at: SCNVector3(0, 0.14, 0)))
        root.addChildNode(cap)

        root.addChildNode(Particles.emitter("zzz", at: SCNVector3(-0.06, 0.08, 0.03),
            Particles.system(image: Emoji.image("💤"), size: 0.03, life: 2.5, speed: 0.05,
                             direction: SCNVector3(-0.5, 1, 0), spread: 20, gravity: 0.03)))
        return root
    }

    override func update(node: SCNNode, face: ARFaceAnchor) {
        let sleepy = face.eyesClosed > 0.55 || face.mouthOpen > 0.55
        node.child("zzz")?.emit(sleepy ? 3 : 0)
    }
}
