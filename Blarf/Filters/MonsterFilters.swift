import ARKit
import SceneKit
import UIKit

/// Fangs, a pale face and a high cape collar. Open wide and bats fly out from behind you.
final class DraculaFilter: FaceFilter {
    init() { super.init(id: "dracula", name: "Dracula", icon: "🧛") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let pale = SCNMaterial()
        pale.lightingModel = .constant
        pale.diffuse.contents = UIColor(red: 0.82, green: 0.84, blue: 0.95, alpha: 1)
        pale.transparency = 0.45
        pale.writesToDepthBuffer = false
        root.addChildNode(Parts.faceMesh(device: device, material: pale))

        // Two fangs hanging over the lower lip, from the upper teeth.
        let tooth = Parts.material(UIColor(white: 0.98, alpha: 1), shiny: true)
        for side: Float in [-1, 1] {
            let fang = Parts.cone(radius: 0.0026, height: 0.012, tooth)
            fang.position = SCNVector3(side * 0.0085, FaceSpot.mouth.y + 0.004, FaceSpot.mouth.z + 0.005)
            fang.eulerAngles.x = .pi  // point down
            root.addChildNode(fang)
        }

        // The collar stands up behind the jaw, black outside and red inside.
        let cape = SCNMaterial()
        cape.diffuse.contents = UIColor(white: 0.06, alpha: 1)
        cape.isDoubleSided = true
        let lining = SCNMaterial()
        lining.diffuse.contents = UIColor(red: 0.7, green: 0.02, blue: 0.08, alpha: 1)
        lining.isDoubleSided = true
        for side: Float in [-1, 1] {
            // A black panel with a narrower red one on its inside, flaring out at the top.
            let collar = SCNNode()
            collar.position = SCNVector3(side * 0.07, -0.098, -0.015)
            collar.eulerAngles = SCNVector3(-0.15, -side * 1.05, side * 0.4)
            collar.addChildNode(Parts.node(SCNBox(width: 0.055, height: 0.085, length: 0.002, chamferRadius: 0.001), cape, at: SCNVector3Zero))
            collar.addChildNode(Parts.node(SCNBox(width: 0.043, height: 0.073, length: 0.001, chamferRadius: 0), lining, at: SCNVector3(0, 0, 0.0016)))
            root.addChildNode(collar)
        }

        let bats = Particles.system(image: Emoji.image("🦇"), size: 0.03, life: 1.6, speed: 0.25,
                                    direction: SCNVector3(0, 1, 0.4), spread: 50, gravity: 0.1,
                                    shape: SCNBox(width: 0.14, height: 0.02, length: 0.02, chamferRadius: 0))
        root.addChildNode(Particles.emitter("bats", at: SCNVector3(0, 0.06, -0.06), bats))
        return root
    }

    override func update(node: SCNNode, face: Face) {
        node.child("bats")?.emit(face.mouthOpen > 0.4 ? 12 : 0)
    }
}

/// A furry wolf face with pointed ears. Open wide to howl.
final class WerewolfFilter: FaceFilter {
    init() { super.init(id: "werewolf", name: "Werewolf", icon: "🐺") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let fur = SCNMaterial()
        fur.lightingModel = .lambert
        fur.diffuse.contents = Self.furPicture
        fur.transparencyMode = .aOne
        fur.writesToDepthBuffer = false
        root.addChildNode(Parts.faceMesh(device: device, material: fur, textured: true))

        let ear = Parts.material(UIColor(red: 0.36, green: 0.27, blue: 0.2, alpha: 1))
        let inside = Parts.material(UIColor(red: 0.75, green: 0.5, blue: 0.45, alpha: 1))
        for side: Float in [-1, 1] {
            let holder = SCNNode()
            holder.position = SCNVector3(side * 0.06, 0.085, -0.01)
            holder.eulerAngles.z = -side * 0.35
            let outer = Parts.cone(radius: 0.022, height: 0.05, ear)
            outer.scale = SCNVector3(1, 1, 0.45)
            holder.addChildNode(outer)
            let pink = Parts.cone(radius: 0.012, height: 0.033, inside)
            pink.position = SCNVector3(0, 0.003, 0.009)
            pink.scale = SCNVector3(1, 1, 0.3)
            holder.addChildNode(pink)
            root.addChildNode(holder)
        }

        let howl = Emoji.sticker(image: Emoji.word("AWOOO!", fill: UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1), outline: UIColor(white: 0.1, alpha: 1)),
                                 width: 0.11, at: SCNVector3(0, 0.15, 0.05))
        howl.name = "howl"
        howl.scale = SCNVector3Zero
        root.addChildNode(howl)
        return root
    }

    override func update(node: SCNNode, face: Face) {
        let s = max(0, min(1, (face.mouthOpen - 0.35) * 3))
        node.child("howl")?.scale = SCNVector3(s, s, s)
    }

    /// Fur for the whole face, laid out as `FaceMeshNode.spot` says: strokes combed down and away
    /// from the nose, a black nose and a paler muzzle.
    static let furPicture: UIImage = {
        let size: CGFloat = 512
        return UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { ctx in
            let g = ctx.cgContext
            UIColor(red: 0.36, green: 0.27, blue: 0.2, alpha: 1).setFill()
            g.fill(CGRect(x: 0, y: 0, width: size, height: size))
            let nose = CGPoint(x: 0.5 * size, y: 0.56 * size)
            let muzzle = CGPoint(x: 0.5 * size, y: 0.68 * size)
            var seed: UInt64 = 7
            func random() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1)
            }
            g.setLineCap(.round)
            for _ in 0..<9000 {
                let p = CGPoint(x: random() * size, y: random() * size)
                let dx = p.x - nose.x, dy = p.y - nose.y
                let away = atan2(dy, dx)
                let angle = away * 0.55 + .pi / 2 * 0.45 + (random() - 0.5) * 0.5  // away from the nose, mostly down
                let length = 7 + random() * 12
                let nearMuzzle = hypot(p.x - muzzle.x, (p.y - muzzle.y) * 1.4) < size * 0.13
                let shade = 0.2 + random() * 0.35 + (nearMuzzle ? 0.35 : 0)
                g.setStrokeColor(UIColor(red: shade * 1.1, green: shade * 0.85, blue: shade * 0.65, alpha: 0.75).cgColor)
                g.setLineWidth(1.2 + random() * 1.6)
                g.move(to: p)
                g.addLine(to: CGPoint(x: p.x + cos(angle) * length, y: p.y + sin(angle) * length))
                g.strokePath()
            }
            UIColor(white: 0.05, alpha: 1).setFill()
            g.fillEllipse(in: CGRect(x: nose.x - size * 0.06, y: nose.y - size * 0.035, width: size * 0.12, height: size * 0.07))
        }
    }()
}
