import ARKit
import SceneKit

/// A funhouse-mirror filter: instead of putting props on the face, it bends the picture itself,
/// bulging some spots out (a giant nose) and pinching others in (tiny eyes). The bending is a
/// screen pass (Blarf/Camera/ScreenBend.swift); this class tells it, every frame, where the spots are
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

    override var isBendy: Bool { true }

    /// The slider, 0...1 (see Strength). Set on the main thread, read on the render thread.
    var amount: Double {
        get { lock.lock(); defer { lock.unlock() }; return slider }
        set { lock.lock(); slider = newValue; lock.unlock() }
    }
    private var slider = Strength.normal
    private let lock = NSLock()

    /// The spots for this frame. At most four.
    func spots(face: Face) -> [Spot] { [] }

    override func bend(face: Face, node: SCNNode, renderer: SCNSceneRenderer, screen: CGSize) -> Bend? {
        let amount = amount
        return .spots(spots(face: face).map { spot in
            let (size, strength) = Strength.tune(radius: CGFloat(spot.radius), strength: CGFloat(spot.strength), amount: amount)
            let (x, y, radius) = Self.onScreen(spot.at, radius: Float(size), node: node, renderer: renderer, screen: screen)
            return SCNVector4(x, y, radius, Float(strength))
        })
    }

    /// Where a round spot on the face lands on screen: its center (0...1 from the top-left) and its
    /// radius in screen heights.
    static func onScreen(_ at: SCNVector3, radius: Float, node: SCNNode, renderer: SCNSceneRenderer, screen: CGSize) -> (Float, Float, Float) {
        let world = node.convertPosition(at, to: nil)
        let center = renderer.projectPoint(world)
        // Measured flat to the screen, so a spot keeps its size when the head turns.
        let right = renderer.pointOfView?.presentation.simdWorldRight ?? SIMD3(1, 0, 0)
        let edge = renderer.projectPoint(SCNVector3(SIMD3<Float>(world) + right * radius))
        let size = hypot(CGFloat(edge.x - center.x), CGFloat(edge.y - center.y)) / screen.height
        return (center.x / Float(screen.width), center.y / Float(screen.height), Float(size))
    }
}

/// A huge nose and teeny eyes. The nose grows when you open your mouth.
final class BigNoseFilter: WarpFilter {
    init() { super.init(id: "bignose", name: "Big Nose", icon: "👃") }

    override func spots(face: Face) -> [Spot] {
        [Spot(at: FaceSpot.noseTip, radius: 0.06, strength: min(0.9, 0.72 + face.mouthOpen * 0.3)),
         Spot(at: face.eye(left: true), radius: 0.026, strength: -0.9),
         Spot(at: face.eye(left: false), radius: 0.026, strength: -0.9)]
    }
}

/// Giant eyes and a tiny mouth. Raise your eyebrows for even bigger eyes.
final class BigEyesFilter: WarpFilter {
    init() { super.init(id: "bigeyes", name: "Big Eyes", icon: "🥺") }

    override func spots(face: Face) -> [Spot] {
        let eyes = min(0.9, 0.7 + face.browsUp * 0.3)
        return [Spot(at: face.eye(left: true), radius: 0.036, strength: eyes),
                Spot(at: face.eye(left: false), radius: 0.036, strength: eyes),
                Spot(at: FaceSpot.mouth, radius: 0.042, strength: -0.9)]
    }
}

/// The whole face squished into the middle. Pucker to squish harder.
final class PinchyFilter: WarpFilter {
    init() { super.init(id: "pinchy", name: "Pinchy", icon: "🤏") }

    override func spots(face: Face) -> [Spot] {
        [Spot(at: SCNVector3(0, 0, 0.06), radius: 0.13, strength: -(0.7 + face.pucker * 0.5))]
    }
}

/// A bobblehead. Puff your cheeks to blow it up even bigger.
final class BigHeadFilter: WarpFilter {
    init() { super.init(id: "bighead", name: "Big Head", icon: "🤯") }

    override func spots(face: Face) -> [Spot] {
        [Spot(at: SCNVector3(0, 0.02, 0.06), radius: 0.14, strength: min(0.85, 0.55 + face.puff * 0.35))]
    }
}

/// A normal face until you open wide: then a giant mouth.
final class BigMouthFilter: WarpFilter {
    init() { super.init(id: "bigmouth", name: "Big Mouth", icon: "👄") }

    override func spots(face: Face) -> [Spot] {
        [Spot(at: FaceSpot.mouth, radius: 0.06, strength: min(0.9, 0.1 + face.mouthOpen * 1.2))]
    }
}

/// Elephant ears. They flap when you open and close your mouth.
final class BigEarsFilter: WarpFilter {
    init() { super.init(id: "bigears", name: "Big Ears", icon: "👂") }

    /// Above 0 when the +x ear is turned toward the camera. Render thread only.
    private var turn: Float = 0

    override func bend(face: Face, node: SCNNode, renderer: SCNSceneRenderer, screen: CGSize) -> Bend? {
        let camera = renderer.pointOfView?.presentation.simdWorldFront ?? SIMD3(0, 0, -1)
        turn = -simd_dot(simd_normalize(node.simdConvertVector(SIMD3(1, 0, 0), to: nil)), camera)
        return super.bend(face: face, node: node, renderer: renderer, screen: screen)
    }

    override func spots(face: Face) -> [Spot] {
        [Float(-1), 1].map { side in
            // An ear the head has turned away isn't there to grow.
            let seen = max(0, min(1, 1 + side * turn * 4))
            return Spot(at: SCNVector3(side * 0.086, 0.003, -0.03), radius: 0.05,
                        strength: min(0.9, 0.7 + face.mouthOpen * 0.2) * seen)
        }
    }
}
