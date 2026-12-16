import ARKit
import SceneKit

// New hair, or none. The wigs sit a little outside the head, and the face hides the part of them
// that's behind it, which leaves a hairline across the forehead. The person's own hair still shows
// wherever it's bigger than the wig. The same filters as Android's HairFilters.kt.

private func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> UIColor {
    UIColor(red: red, green: green, blue: blue, alpha: 1)
}

private func part(_ geometry: SCNGeometry, _ material: SCNMaterial, at position: SCNVector3 = SCNVector3Zero,
                  turn: SCNVector3 = SCNVector3Zero, scale: SCNVector3 = SCNVector3(1, 1, 1)) -> SCNNode {
    let node = Parts.node(geometry, material, at: position)
    node.eulerAngles = turn
    node.scale = scale
    return node
}

/// The top and back of a head, from the hairline back.
private func scalp(_ material: SCNMaterial, size: Float = 1) -> SCNNode {
    part(SCNSphere(radius: 0.1), material, at: SCNVector3(0, 0.068, -0.048), scale: SCNVector3(0.88 * size, 0.94 * size, 0.86 * size))
}

/// A bare head in the person's own skin color, in a node named "skin".
private func bareHead() -> SCNNode {
    let skin = Parts.material(.white, shiny: true)
    let head = scalp(skin)
    head.name = "skin"
    head.position = SCNVector3(0, 0.064, -0.041)  // down over the temples, where short hair starts
    // And a forehead, just in front of the real one, over any hair that falls across it.
    head.addChildNode(part(SCNSphere(radius: 0.1), skin, at: SCNVector3(0, 0.016, 0.015), scale: SCNVector3(1, 0.86, 1)))
    return head
}

/// No hair at all. Raise your eyebrows and it gleams.
final class BaldFilter: FaceFilter {
    init() { super.init(id: "bald", name: "Baldy", icon: "🥚") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        root.addChildNode(bareHead())
        root.addChildNode(Particles.emitter("gleam", at: SCNVector3(0.04, 0.145, 0.02),
            Particles.system(image: Emoji.image("✨"), size: 0.022, life: 0.6, speed: 0.03,
                             direction: SCNVector3(0, 1, 0.3), spread: 60, gravity: 0)))
        return root
    }

    override func update(node: SCNNode, face: Face) {
        node.child("skin")?.geometry?.firstMaterial?.diffuse.contents = face.skin
        node.child("gleam")?.emit(face.browsUp > 0.35 ? 9 : 0.6)
    }
}

/// A great big afro with a comb in it. Open your mouth: bigger.
final class AfroFilter: FaceFilter {
    init() { super.init(id: "afro", name: "Afro", icon: "🕺") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let hair = SCNNode()
        hair.name = "hair"
        let browns = [rgb(0.17, 0.1, 0.07), rgb(0.22, 0.13, 0.09), rgb(0.13, 0.08, 0.06)].map { Parts.material($0) }
        hair.addChildNode(part(SCNSphere(radius: 0.1), browns[2], at: SCNVector3(0, 0.012, 0), scale: SCNVector3(1.18, 1.12, 0.95)))
        // Curls all over it, evenly spread: each a golden angle round from the last.
        for k in 0..<90 {
            let y = 1 - 1.55 * Float(k) / 89
            let ring = sqrt(1 - y * y)
            let turn = Float(k) * 2.39996
            hair.addChildNode(Parts.ball(0.021 + 0.004 * CGFloat(k % 3), browns[k % 3],
                                         at: SCNVector3(cos(turn) * ring * 0.118, 0.012 + y * 0.112, sin(turn) * ring * 0.09)))
        }
        let comb = SCNNode()
        comb.position = SCNVector3(0.075, 0.11, 0.045)
        comb.eulerAngles.z = -0.6
        let pink = Parts.material(rgb(1, 0.3, 0.6), shiny: true)
        comb.addChildNode(part(SCNBox(width: 0.05, height: 0.016, length: 0.006, chamferRadius: 0.002), pink, at: SCNVector3(0, 0.02, 0)))
        for k in -2...2 {
            comb.addChildNode(part(SCNBox(width: 0.004, height: 0.04, length: 0.004, chamferRadius: 0), pink, at: SCNVector3(Float(k) * 0.011, -0.006, 0)))
        }
        hair.addChildNode(comb)
        root.addChildNode(hair)
        return root
    }

    override func update(node: SCNNode, face: Face) {
        guard let hair = node.child("hair") else { return }
        let open = face.mouthOpen
        let size = 1 + open * 0.45
        hair.scale = SCNVector3(size, size, size)
        hair.position = SCNVector3(0, 0.09 + open * 0.045, -0.062 - open * 0.03)  // up, not over the eyes
    }
}

/// A shaved head with a row of neon spikes that stand up tall when you raise your eyebrows.
final class MohawkFilter: FaceFilter {
    init() { super.init(id: "mohawk", name: "Mohawk", icon: "🤘") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        root.addChildNode(bareHead())
        let colors = [rgb(1, 0.2, 0.6), rgb(0.85, 0.25, 0.85), rgb(0.6, 0.35, 0.95), rgb(0.3, 0.5, 1)]
        for k in 0..<9 {
            let back = 0.62 + Float(k) * 0.2  // from the hairline, over the top, to the back
            let spike = SCNNode()
            spike.name = "spike"
            spike.position = SCNVector3(0, 0.07 + sin(back) * 0.084, -0.048 + cos(back) * 0.076 + max(0, cos(back)) * 0.018)  // in front, out of the forehead
            spike.eulerAngles.x = .pi / 2 - back  // straight out of the head
            // Taller behind, so each shows.
            spike.addChildNode(Parts.cone(radius: 0.021, height: 0.05 + CGFloat(min(k, 5)) * 0.013,
                                          Parts.material(colors[k % colors.count], shiny: true)))
            root.addChildNode(spike)
        }
        return root
    }

    override func update(node: SCNNode, face: Face) {
        node.child("skin")?.geometry?.firstMaterial?.diffuse.contents = face.skin
        for spike in node.childNodes where spike.name == "spike" { spike.scale = SCNVector3(1, 0.8 + face.browsUp * 0.9, 1) }
    }
}

/// Red braids with bows. Open your mouth and they fly up.
final class PigtailsFilter: FaceFilter {
    init() { super.init(id: "pigtails", name: "Pigtails", icon: "🎀") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let red = Parts.material(rgb(0.86, 0.33, 0.1)), dark = Parts.material(rgb(0.72, 0.25, 0.07))
        let blue = Parts.material(rgb(0.3, 0.62, 1), shiny: true)
        root.addChildNode(scalp(red, size: 1.07))
        for side: Float in [-1, 1] {
            // A fringe, parted in the middle.
            for k in 0..<4 {
                let n = Float(k)
                root.addChildNode(part(SCNCapsule(capRadius: 0.012, height: 0.062), k % 2 == 0 ? red : dark,
                                       at: SCNVector3(side * (0.017 + n * 0.0165), 0.106 - n * 0.0075, 0.038 - n * 0.0095),
                                       turn: SCNVector3(-0.35, 0, side * (1 - n * 0.13))))
            }
            let braid = SCNNode()
            braid.name = side < 0 ? "left" : "right"
            braid.position = SCNVector3(side * 0.087, 0.05, -0.03)
            for k in 0..<7 {
                let n = Float(k)
                braid.addChildNode(part(SCNSphere(radius: 0.0175 - CGFloat(k) * 0.0008), k % 2 == 0 ? red : dark,
                                        at: SCNVector3(side * (0.014 + n * 0.003), -0.006 - n * 0.0215, 0), scale: SCNVector3(1.05, 0.85, 0.9)))
            }
            let x = side * 0.035, y: Float = -0.158
            for wing: Float in [-1, 1] {
                braid.addChildNode(part(SCNSphere(radius: 0.013), blue, at: SCNVector3(x + wing * 0.014, y, 0.008),
                                        turn: SCNVector3(0, 0, wing * 0.4), scale: SCNVector3(1.2, 0.75, 0.5)))
            }
            braid.addChildNode(Parts.ball(0.006, blue, at: SCNVector3(x, y, 0.012)))
            braid.addChildNode(part(SCNCone(topRadius: 0, bottomRadius: 0.012, height: 0.03), red, at: SCNVector3(x, y - 0.016, 0)))
            root.addChildNode(braid)
        }
        return root
    }

    override func update(node: SCNNode, face: Face) {
        for side: Float in [-1, 1] { node.child(side < 0 ? "left" : "right")?.eulerAngles.z = side * (0.12 + face.mouthOpen * 2) }
    }
}

/// A haircut done with a mixing bowl. Raise your eyebrows: up it goes, like a lid.
final class BowlCutFilter: FaceFilter {
    init() { super.init(id: "bowlcut", name: "Bowl Cut", icon: "🥣") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let lid = SCNNode()
        lid.name = "lid"
        let brown = Parts.material(rgb(0.36, 0.2, 0.1)), dark = Parts.material(rgb(0.29, 0.155, 0.075))
        lid.addChildNode(scalp(brown))
        // Straight locks all round, cut off level above the eyebrows.
        for k in 0..<25 {
            let a = -2.05 + 4.1 * Float(k) / 24
            lid.addChildNode(part(SCNBox(width: 0.018, height: 0.06, length: 0.012, chamferRadius: 0), k % 2 == 0 ? brown : dark,
                                  at: SCNVector3(sin(a) * 0.094, 0.083, -0.035 + cos(a) * 0.1), turn: SCNVector3(0, a, 0)))
        }
        lid.addChildNode(part(SCNSphere(radius: 0.1), brown, at: SCNVector3(0, 0.108, -0.035), scale: SCNVector3(1, 0.66, 1.06)))
        root.addChildNode(lid)
        return root
    }

    override func update(node: SCNNode, face: Face) {
        guard let lid = node.child("lid") else { return }
        let lift = face.browsUp
        lid.position = SCNVector3(0, lift * 0.05, -lift * 0.01)
        lid.eulerAngles.x = -lift * 0.25
    }
}

/// Golden fairy-tale hair, down past the shoulders. Smile: flowers.
final class LongLocksFilter: FaceFilter {
    init() { super.init(id: "locks", name: "Long Locks", icon: "👸") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let golds = [rgb(0.98, 0.78, 0.3), rgb(0.93, 0.69, 0.22), rgb(1, 0.84, 0.42)].map { Parts.material($0) }
        root.addChildNode(scalp(golds[0], size: 1.08))
        for side: Float in [-1, 1] {
            // Wavy locks from the temples down, each a chain of strands leaning left, then right, all together.
            for k in 0..<12 {
                let x = 0.079 + Float(k % 4) * 0.0105, y = 0.075 - Float(k % 3) * 0.006, z = 0.008 - Float(k) * 0.005
                for j in 0..<6 {
                    root.addChildNode(part(SCNCapsule(capRadius: 0.0115, height: 0.072), golds[k % 3],
                                           at: SCNVector3(side * (x + Float(j) * 0.002), y - 0.02 - Float(j) * 0.046, z),
                                           turn: SCNVector3(0, 0, j % 2 == 0 ? 0.17 : -0.17)))
                }
            }
            // Swept across the forehead from the part.
            for k in 0..<4 {
                let n = Float(k)
                root.addChildNode(part(SCNCapsule(capRadius: 0.0125, height: 0.075), golds[(k + 1) % 3],
                                       at: SCNVector3(side * (0.026 + n * 0.0135), 0.112 - n * 0.0105, 0.037 - n * 0.0085),
                                       turn: SCNVector3(-0.3, 0, side * (1.02 - n * 0.2))))
            }
            root.addChildNode(Emoji.sticker("🌸", width: 0.03, at: SCNVector3(side * 0.07, 0.115, 0.032)))
        }
        root.addChildNode(Particles.emitter("flowers", at: SCNVector3(0, 0.17, 0),
            Particles.system(image: Emoji.image("🌼"), size: 0.018, life: 2, speed: 0.05,
                             direction: SCNVector3(0, 1, 0.2), spread: 80, gravity: -0.12, spin: true)))
        return root
    }

    override func update(node: SCNNode, face: Face) {
        node.child("flowers")?.emit(face.smile > 0.3 ? CGFloat(12 * face.smile) : 0)
    }
}

/// Hair in the color of the person's own eyebrows: two shades, so strands show.
private final class OwnHair {
    private let light = Parts.material(.brown), dark = Parts.material(.brown)

    func strand(_ k: Int) -> SCNMaterial { k % 2 == 0 ? light : dark }

    func match(_ face: Face) {
        var (r, g, b): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
        face.hair.getRed(&r, green: &g, blue: &b, alpha: nil)
        light.diffuse.contents = rgb(r * 0.95, g * 0.95, b * 0.95)
        dark.diffuse.contents = rgb(r * 0.7, g * 0.7, b * 0.7)
    }
}

/// Eyebrows like caterpillars. The slider takes them from bushy, to joined in the middle, to
/// enormous. Raise them and they wriggle.
final class UnibrowFilter: FaceFilter {
    private static let strands = 13  // each side
    private static let rise: Float = 0.021  // from the eye up to the eyebrow
    private let hair = OwnHair()

    init() { super.init(id: "unibrow", name: "Unibrow", icon: "🐛", startingAmount: 0.5) }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        for k in 0...Self.strands * 2 { root.addChildNode(Parts.node(SCNSphere(radius: 1), hair.strand(k), at: SCNVector3Zero)) }
        return root
    }

    override func update(node: SCNNode, face: Face) {
        hair.match(face)
        let wriggle = Float(CACurrentMediaTime().truncatingRemainder(dividingBy: 1000)) * 15
        let amount = Float(self.amount)
        let size = 0.0032 + amount * amount * 0.0145
        let inner = 0.013 * max(0, 1 - amount * 2)  // joined from halfway
        for (k, strand) in node.childNodes.enumerated() {
            let along = Float(k - Self.strands) / Float(Self.strands)  // -1 at one end, 1 at the other
            let side: Float = along < 0 ? -1 : 1, out = abs(along)
            let eye = face.eye(left: along >= 0)
            let x = side * (inner + (abs(eye.x) + 0.024 - inner) * out)
            var y = eye.y + Self.rise + 0.005 * sin(out * 2.6) - 0.004 * out * out + size * 0.35
            y += sin(wriggle + Float(k) * 0.9) * 0.0045 * face.browsUp
            strand.position = SCNVector3(x, y, 0.0635 - x * x * 6.5)
            strand.scale = SCNVector3(0.0042 + size * 0.25, size * (1 - 0.55 * out * out), 0.004 + size * 0.3)
            strand.eulerAngles.z = -side * (0.35 + 0.75 * out) + (k % 2 == 0 ? 0.12 : -0.12)
        }
        // The one in the middle is there only once they've joined.
        node.childNodes[Self.strands].isHidden = inner > 0.004
    }
}

/// A beard and mustache, from short to wizard length with the slider. It wags when you talk.
final class BeardFilter: FaceFilter {
    private let hair = OwnHair()

    init() { super.init(id: "beard", name: "Beard", icon: "🧔", startingAmount: 0.35) }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))
        let beard = SCNNode()
        beard.name = "beard"
        for row in 0..<3 {
            for k in -7...7 { beard.addChildNode(Parts.node(SCNSphere(radius: 1), hair.strand(k + row + 8), at: SCNVector3Zero)) }
        }
        root.addChildNode(beard)
        for side: Float in [-1, 1] {
            for k in 0..<3 {
                let n = Float(k)
                root.addChildNode(part(SCNSphere(radius: 1), hair.strand(k),
                                       at: SCNVector3(side * (0.009 + n * 0.0095), -0.0275 - n * n * 0.0022, 0.071 - n * 0.005),
                                       turn: SCNVector3(0, 0, side * (1.25 - n * 0.3)), scale: SCNVector3(0.0062, 0.0125, 0.006)))
            }
        }
        return root
    }

    override func update(node: SCNNode, face: Face) {
        hair.match(face)
        guard let beard = node.child("beard") else { return }
        let amount = Float(self.amount)
        let long = 0.016 + amount * amount * 0.2
        beard.position = SCNVector3(0, -0.024 * face.mouthOpen, -0.004 * face.mouthOpen)
        for (i, strand) in beard.childNodes.enumerated() {
            let row = Float(i / 15)  // 0 at the back
            let u = Float(i % 15 - 7) / 7
            let around = u * 1.3
            let middle = cos(around)
            // Along the jaw from ear to ear, longest in the middle and drawn in toward the tip. The
            // front row stays short, so the chin is always covered.
            let front = row == 2
            let length = (0.014 + (front ? min(long, 0.03) : long) * (0.25 + 0.75 * middle * middle)) * (1 - row * 0.16)
            strand.position = SCNVector3(sin(around) * 0.0665 * (1 - (front ? 0 : 0.3) * amount * middle),
                                         -0.062 + (1 - middle) * 0.07 + min(0.009, length * 0.25) - length + row * 0.003,
                                         -0.014 + middle * (0.058 + row * 0.004))
            strand.scale = SCNVector3(0.0095, length, 0.0095)
            strand.eulerAngles.z = -u * (0.1 + amount * 0.25) + (i % 2 == 0 ? 0.05 : -0.05)
        }
    }
}
