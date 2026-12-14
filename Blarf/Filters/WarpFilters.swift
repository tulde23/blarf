import ARKit
import SceneKit

/// A funhouse-mirror filter: instead of putting props on the face, it bends the picture itself,
/// bulging some spots out (a giant nose) and pinching others in (tiny eyes). The bending is a
/// screen pass (Blarf/Camera/Warp.metal); this class tells it, every frame, where the spots are
/// on screen and how strong. Subclasses only say which spots, from the face's expressions.
class WarpFilter: FaceFilter {
    /// One round spot, in face space like a prop.
    struct Spot {
        var at: SCNVector3
        /// Its size on the face, in meters.
        var radius: Float
        /// Above 0 bulges (up to about 0.9), below 0 pinches.
        var strength: Float
    }

    private static let slots = 4
    private let warp: SCNTechnique?

    override init(id: String, name: String, icon: String) {
        warp = Self.makeTechnique()
        super.init(id: id, name: name, icon: icon)
    }

    override var technique: SCNTechnique? { warp }

    /// The spots for this frame. At most four.
    func spots(face: ARFaceAnchor) -> [Spot] { [] }

    override func updateScreen(face: ARFaceAnchor, node: SCNNode, renderer: SCNSceneRenderer, screen: CGSize) {
        guard let warp, screen.width > 0, screen.height > 0 else { return }
        guard face.isTracked else { return faceLost() }

        let spots = spots(face: face)
        for slot in 0..<Self.slots {
            var value = SCNVector4Zero
            if slot < spots.count {
                let spot = spots[slot]
                // Where the spot's centre and its edge land on screen.
                let center = renderer.projectPoint(node.convertPosition(spot.at, to: nil))
                let edgeAt = SCNVector3(spot.at.x + spot.radius, spot.at.y, spot.at.z)
                let edge = renderer.projectPoint(node.convertPosition(edgeAt, to: nil))
                let radius = hypot(CGFloat(edge.x - center.x), CGFloat(edge.y - center.y)) / screen.height
                value = SCNVector4(Float(CGFloat(center.x) / screen.width), Float(CGFloat(center.y) / screen.height),
                                   Float(radius), spot.strength)
            }
            warp.setValue(NSValue(scnVector4: value), forKey: "spot\(slot)")
        }
        warp.setValue(NSNumber(value: Float(screen.width / screen.height)), forKey: "aspect")
    }

    /// No face: straighten the picture back out.
    override func faceLost() {
        for slot in 0..<Self.slots {
            warp?.setValue(NSValue(scnVector4: SCNVector4Zero), forKey: "spot\(slot)")
        }
    }

    private static func makeTechnique() -> SCNTechnique? {
        var inputs: [String: String] = ["colorSampler": "COLOR", "aspect": "aspect"]
        var symbols: [String: Any] = ["aspect": ["type": "float"]]
        for slot in 0..<slots {
            inputs["spot\(slot)"] = "spot\(slot)"
            symbols["spot\(slot)"] = ["type": "vec4"]
        }
        let technique = SCNTechnique(dictionary: [
            "passes": [
                "blarf_warp": [
                    "draw": "DRAW_QUAD",
                    "metalVertexShader": "blarf_warp_vertex",
                    "metalFragmentShader": "blarf_warp_fragment",
                    "inputs": inputs,
                    "outputs": ["color": "COLOR"],
                ],
            ],
            "sequence": ["blarf_warp"],
            "symbols": symbols,
        ])
        for slot in 0..<slots {
            technique?.setValue(NSValue(scnVector4: SCNVector4Zero), forKey: "spot\(slot)")
        }
        technique?.setValue(NSNumber(value: Float(0.46)), forKey: "aspect")
        return technique
    }
}

/// A huge nose and teeny eyes. The nose grows when you open your mouth.
final class BigNoseFilter: WarpFilter {
    init() { super.init(id: "bignose", name: "Big Nose", icon: "👃") }

    override func spots(face: ARFaceAnchor) -> [Spot] {
        [Spot(at: FaceSpot.noseTip, radius: 0.045, strength: min(0.85, 0.5 + face.mouthOpen * 0.35)),
         Spot(at: face.eye(left: true), radius: 0.022, strength: -0.6),
         Spot(at: face.eye(left: false), radius: 0.022, strength: -0.6)]
    }
}

/// Giant eyes and a tiny mouth. Raise your eyebrows for even bigger eyes.
final class BigEyesFilter: WarpFilter {
    init() { super.init(id: "bigeyes", name: "Big Eyes", icon: "🥺") }

    override func spots(face: ARFaceAnchor) -> [Spot] {
        let eyes = min(0.85, 0.55 + face.browsUp * 0.3)
        return [Spot(at: face.eye(left: true), radius: 0.03, strength: eyes),
                Spot(at: face.eye(left: false), radius: 0.03, strength: eyes),
                Spot(at: FaceSpot.mouth, radius: 0.035, strength: -0.55)]
    }
}

/// The whole face squished into the middle. Pucker to squish harder.
final class PinchyFilter: WarpFilter {
    init() { super.init(id: "pinchy", name: "Pinchy", icon: "🤏") }

    override func spots(face: ARFaceAnchor) -> [Spot] {
        [Spot(at: SCNVector3(0, 0, 0.06), radius: 0.1, strength: -(0.45 + face.pucker * 0.4))]
    }
}

/// A bobblehead. Puff your cheeks to blow it up even bigger.
final class BigHeadFilter: WarpFilter {
    init() { super.init(id: "bighead", name: "Big Head", icon: "🤯") }

    override func spots(face: ARFaceAnchor) -> [Spot] {
        [Spot(at: SCNVector3(0, 0.01, 0.06), radius: 0.11, strength: min(0.85, 0.4 + face.puff * 0.4))]
    }
}

/// A normal face until you open wide: then a giant mouth.
final class BigMouthFilter: WarpFilter {
    init() { super.init(id: "bigmouth", name: "Big Mouth", icon: "👄") }

    override func spots(face: ARFaceAnchor) -> [Spot] {
        [Spot(at: FaceSpot.mouth, radius: 0.045, strength: min(0.85, 0.1 + face.mouthOpen * 0.8))]
    }
}
