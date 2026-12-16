import ARKit
import SceneKit

/// A bubblegum bubble that grows while you pucker or puff your cheeks, then pops.
final class BubblegumFilter: FaceFilter {
    init() { super.init(id: "bubblegum", name: "Bubblegum", icon: "🫧") }

    // Render thread only.
    private var size: Float = 0      // 0 (none) to 1 (about to pop)
    private var popFrames = 0        // frames left of the pop's burst
    private var restFrames = 0       // a short pause after a pop before the next bubble

    private let radius: Float = 0.045

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let gum = Parts.material(UIColor(red: 1, green: 0.45, blue: 0.72, alpha: 1), shiny: true)
        gum.transparency = 0.88
        let bubble = Parts.ball(CGFloat(radius), gum, at: FaceSpot.mouth)
        bubble.name = "bubble"
        bubble.isHidden = true
        root.addChildNode(bubble)

        root.addChildNode(Particles.emitter("pop", at: SCNVector3(FaceSpot.mouth.x, FaceSpot.mouth.y, FaceSpot.mouth.z + 0.04),
            Particles.system(size: 0.008, life: 0.6, speed: 0.3, direction: SCNVector3(0, 0, 1), spread: 180,
                             gravity: -0.4, color: UIColor(red: 1, green: 0.45, blue: 0.72, alpha: 1)),
            Particles.system(image: Emoji.word("POP!", fill: .white, outline: UIColor(red: 0.9, green: 0.2, blue: 0.5, alpha: 1)),
                             size: 0.05, life: 0.6, speed: 0.05, direction: SCNVector3(0, 1, 0.5), spread: 20, gravity: 0)))
        return root
    }

    override func update(node: SCNNode, face: Face) {
        let blowing = max(face.pucker, face.puff) > 0.35

        if restFrames > 0 {
            restFrames -= 1
        } else if blowing {
            size += 0.011
        } else {
            size = max(0, size - 0.03)
        }

        let pop = node.child("pop")
        if size >= 1 {
            size = 0
            popFrames = 3
            restFrames = 30
            pop?.particleSystems?.first?.birthRate = 2500
            pop?.particleSystems?.last?.birthRate = 40
        } else if popFrames > 0 {
            popFrames -= 1
            if popFrames == 0 { pop?.emit(0) }
        }

        guard let bubble = node.child("bubble") else { return }
        bubble.isHidden = size < 0.03
        let s = 0.15 + size * 0.85
        bubble.scale = SCNVector3(s, s, s)
        // It sits in front of the lips, growing outward.
        bubble.position = SCNVector3(FaceSpot.mouth.x, FaceSpot.mouth.y, FaceSpot.mouth.z + 0.006 + radius * s)
    }
}

/// Pixel sunglasses that drop out of the air onto your eyes. Raise your eyebrows and they fly up
/// above your head; raise them again and they drop back down.
final class CoolFilter: FaceFilter {
    init() { super.init(id: "cool", name: "Cool", icon: "😎") }

    // Render thread only.
    private var on = true
    private var armed = true          // eyebrows came back down since the last switch
    private var drop: Float = 0       // 0 up above the head, 1 on the eyes

    private let parked: Float = 0.16

    override func makeNode(device: MTLDevice) -> SCNNode {
        on = true
        drop = 0
        let root = SCNNode()
        let shades = Emoji.sticker(image: Self.pixelShades, width: 0.14, at: SCNVector3(0, parked, 0.08))
        shades.name = "shades"
        root.addChildNode(shades)
        return root
    }

    override func update(node: SCNNode, face: Face) {
        if armed, face.browsUp > 0.5 {
            on.toggle()
            armed = false
        } else if face.browsUp < 0.25 {
            armed = true
        }
        // Falls fast with a little settle; rises a bit slower.
        drop += ((on ? 1 : 0) - drop) * (on ? 0.22 : 0.12)

        // The picture is square with the glasses in its middle, so centre it on the eye line.
        let y = parked + (FaceSpot.eyeLine - parked) * drop
        node.child("shades")?.position = SCNVector3(0, y, 0.075)
    }

    /// Blocky black sunglasses with white glints, on a transparent square.
    private static let pixelShades: UIImage = {
        let rows = [
            "XXXXXXXXXXXXXXXXXXXXXXXXXX",
            "..XWWXXXXXX..XWWXXXXXX....",
            "..XXWWXXXXX..XXWWXXXXX....",
            "..XXXXXXXXX..XXXXXXXXX....",
            "...XXXXXXX....XXXXXXX.....",
        ]
        let cell: CGFloat = 12
        let side = cell * 26
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { ctx in
            let top = (side - cell * CGFloat(rows.count)) / 2
            for (r, row) in rows.enumerated() {
                for (c, ch) in row.enumerated() where ch != "." {
                    (ch == "W" ? UIColor.white : UIColor.black).setFill()
                    ctx.fill(CGRect(x: CGFloat(c) * cell + cell * 1.5, y: top + CGFloat(r) * cell, width: cell, height: cell))
                }
            }
        }
    }()
}

/// Angry eyebrows. Frown or puff your cheeks and you go red, with steam out of your ears.
final class SteamyFilter: FaceFilter {
    init() { super.init(id: "steamy", name: "Steamy", icon: "😤") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let blush = SCNMaterial()
        blush.lightingModel = .constant
        blush.diffuse.contents = UIColor(red: 1, green: 0.1, blue: 0.1, alpha: 1)
        blush.transparency = 0
        blush.writesToDepthBuffer = false
        let face = Parts.faceMesh(device: device, material: blush)
        face.name = "red"
        root.addChildNode(face)

        let brow = Parts.material(UIColor(red: 0.18, green: 0.1, blue: 0.06, alpha: 1))
        for side: Float in [-1, 1] {
            let b = Parts.node(SCNBox(width: 0.036, height: 0.008, length: 0.006, chamferRadius: 0.003), brow,
                               at: SCNVector3(side * 0.032, 0.05, 0.068))
            b.name = side < 0 ? "browL" : "browR"
            root.addChildNode(b)

            root.addChildNode(Particles.emitter(side < 0 ? "steamL" : "steamR", at: SCNVector3(side * 0.075, 0.005, -0.01),
                Particles.system(size: 0.025, life: 1.2, speed: 0.12, direction: SCNVector3(side * 0.6, 1, 0),
                                 spread: 15, gravity: 0.05, color: UIColor(white: 1, alpha: 0.8))))
        }

        let anger = Emoji.sticker("💢", width: 0.03, at: SCNVector3(0.05, 0.075, 0.07))
        anger.name = "anger"
        root.addChildNode(anger)
        return root
    }

    override func update(node: SCNNode, face: Face) {
        let mad = min(1, max(face.browsDown, face.puff) * 1.3)
        node.child("red")?.geometry?.firstMaterial?.transparency = CGFloat(mad * 0.5)
        for (name, side) in [("browL", Float(-1)), ("browR", 1)] {
            node.child(name)?.eulerAngles.z = side * (0.2 + mad * 0.45)
        }
        let steam: CGFloat = mad > 0.45 ? 30 : 0
        node.child("steamL")?.emit(steam)
        node.child("steamR")?.emit(steam)
        let s = mad * 1.2
        node.child("anger")?.scale = SCNVector3(s, s, s)
    }
}

/// A pale ghost face with little ghosts circling your head. Open wide for a BOO!
final class BooFilter: FaceFilter {
    init() { super.init(id: "boo", name: "Boo", icon: "👻") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let pale = SCNMaterial()
        pale.lightingModel = .constant
        pale.diffuse.contents = UIColor(red: 0.93, green: 0.95, blue: 1, alpha: 1)
        pale.transparency = 0.62
        pale.writesToDepthBuffer = false
        root.addChildNode(Parts.faceMesh(device: device, material: pale))

        let orbit = SCNNode()
        orbit.position = SCNVector3(0, 0.05, -0.02)
        for i in 0..<3 {
            let angle = Float(i) / 3 * 2 * .pi
            let ghost = Emoji.sticker("👻", width: 0.04, at: SCNVector3(sin(angle) * 0.13, Float(i) * 0.02, cos(angle) * 0.13))
            ghost.constraints = [SCNBillboardConstraint()]
            ghost.bob(by: 0.012, seconds: 1.4 + Double(i) * 0.3)
            orbit.addChildNode(ghost)
        }
        orbit.spin(y: 6)
        root.addChildNode(orbit)

        let boo = Emoji.sticker(image: Emoji.word("BOO!", fill: .white, outline: UIColor(red: 0.35, green: 0.2, blue: 0.6, alpha: 1)),
                                width: 0.12, at: SCNVector3(0, FaceSpot.mouth.y - 0.035, FaceSpot.mouth.z + 0.04))
        boo.name = "boo"
        boo.scale = SCNVector3(0.001, 0.001, 0.001)
        root.addChildNode(boo)
        return root
    }

    override func update(node: SCNNode, face: Face) {
        let s = max(0.001, min(1, (face.mouthOpen - 0.25) * 2.2))
        node.child("boo")?.scale = SCNVector3(s, s, s)
    }
}

/// A red hero mask and a lightning bolt. Open your mouth for POW!
final class HeroFilter: FaceFilter {
    init() { super.init(id: "hero", name: "Hero", icon: "🦸") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        // Two halves, each turned back a little so the mask follows the curve of the face.
        let red = Parts.material(UIColor(red: 0.85, green: 0.1, blue: 0.15, alpha: 1), shiny: true)
        for side: Float in [-1, 1] {
            let shape = UIBezierPath(roundedRect: CGRect(x: -0.033, y: -0.018, width: 0.066, height: 0.036), cornerRadius: 0.016)
            shape.append(UIBezierPath(ovalIn: CGRect(x: -0.015, y: -0.009, width: 0.03, height: 0.018)))
            shape.usesEvenOddFillRule = true
            let half = Parts.node(SCNShape(path: shape, extrusionDepth: 0.003), red,
                                  at: SCNVector3(side * 0.032, FaceSpot.eyeLine, 0.054))
            half.eulerAngles.y = side * 0.38
            root.addChildNode(half)
        }
        root.addChildNode(Emoji.sticker("⚡️", width: 0.035, at: SCNVector3(0, 0.075, 0.075)))

        let pow = Emoji.word("POW!", fill: UIColor(red: 1, green: 0.85, blue: 0.1, alpha: 1), outline: UIColor(red: 0.85, green: 0.1, blue: 0.15, alpha: 1))
        let zap = Emoji.word("ZAP!", fill: UIColor(red: 0.3, green: 0.8, blue: 1, alpha: 1), outline: UIColor(red: 0.1, green: 0.15, blue: 0.5, alpha: 1))
        root.addChildNode(Particles.emitter("pow", at: FaceSpot.mouth,
            Particles.system(image: pow, size: 0.06, life: 0.9, speed: 0.25, direction: SCNVector3(0, 0.4, 1), spread: 60, gravity: 0),
            Particles.system(image: zap, size: 0.06, life: 0.9, speed: 0.25, direction: SCNVector3(0, 0.4, 1), spread: 60, gravity: 0),
            Particles.system(image: Emoji.image("💥"), size: 0.04, life: 0.7, speed: 0.3, direction: SCNVector3(0, 0.3, 1), spread: 70, gravity: 0)))
        return root
    }

    override func update(node: SCNNode, face: Face) {
        node.child("pow")?.emit(face.mouthOpen > 0.4 ? 5 : 0)
    }
}
