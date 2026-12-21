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

    init(id: String, name: String, icon: String) { super.init(id: id, name: name, icon: icon, startingAmount: Strength.normal) }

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

/// A bobblehead: it wobbles on a spring when you move. Puff your cheeks to blow it up even bigger.
final class BigHeadFilter: WarpFilter {
    init() { super.init(id: "bighead", name: "Big Head", icon: "🤯") }

    override func spots(face: Face) -> [Spot] {
        [Spot(at: SCNVector3(0, 0.02, 0.06), radius: 0.14, strength: min(0.85, 0.55 + face.puff * 0.35))]
    }

    // The bulge's middle on screen, chasing the head's on a spring. Render thread only.
    private var at: SIMD2<Float>?
    private var speed = SIMD2<Float>(0, 0)
    private var last = 0.0

    override func bend(face: Face, node: SCNNode, renderer: SCNSceneRenderer, screen: CGSize) -> Bend? {
        guard case .spots(var spots)? = super.bend(face: face, node: node, renderer: renderer, screen: screen),
              var spot = spots.first else { return nil }
        let now = CACurrentMediaTime()
        let dt = Float(min(0.05, max(0, now - last)))
        last = now
        let target = SIMD2(spot.x, spot.y)
        var here = at ?? target
        if dt > 0 {
            // Springy, and only a little damped, so it overshoots and wobbles before settling.
            speed += ((target - here) * 260 - speed * 7) * dt
            here += speed * dt
        }
        // Never so far behind that the face slips out of the bulge.
        let behind = here - target
        let most = spot.z * 0.35
        if simd_length(behind) > most { here = target + simd_normalize(behind) * most }
        at = here
        spot.x = here.x
        spot.y = here.y
        spots[0] = spot
        return .spots(spots)
    }
}

/// Stuffed chipmunk cheeks. Puff them out to stuff them fuller.
final class ChipmunkFilter: WarpFilter {
    init() { super.init(id: "chipmunk", name: "Chipmunk", icon: "🐿️") }

    override func spots(face: Face) -> [Spot] {
        let stuffed = min(0.9, 0.8 + face.puff * 0.1)
        return [Float(-1), 1].map { side in Spot(at: SCNVector3(side * 0.046, -0.036, 0.045), radius: 0.048, strength: stuffed) }
    }
}

/// Round chubby cheeks and a double chin. Puff your cheeks for more.
final class ChubbyFilter: WarpFilter {
    init() { super.init(id: "chubby", name: "Chubby", icon: "🐹") }

    override func spots(face: Face) -> [Spot] {
        let round = min(0.88, 0.7 + face.puff * 0.18)
        return [Spot(at: SCNVector3(-0.05, -0.048, 0.04), radius: 0.056, strength: round),
                Spot(at: SCNVector3(0.05, -0.048, 0.04), radius: 0.056, strength: round),
                Spot(at: SCNVector3(0, -0.08, 0.045), radius: 0.05, strength: 0.6)]
    }
}

/// A great big chin. Open your mouth and it gets even bigger.
final class BigChinFilter: WarpFilter {
    init() { super.init(id: "bigchin", name: "Big Chin", icon: "🗿") }

    override func spots(face: Face) -> [Spot] {
        [Spot(at: SCNVector3(0, -0.07, 0.05), radius: 0.062, strength: min(0.9, 0.84 + face.mouthOpen * 0.06))]
    }
}

/// Huge nostrils that flare as you breathe. Scrunch your nose to flare them wide.
final class NostrilsFilter: WarpFilter {
    init() { super.init(id: "nostrils", name: "Nostrils", icon: "🐽") }

    override func spots(face: Face) -> [Spot] {
        let breathe = Float(0.5 + 0.5 * sin(CACurrentMediaTime() * 3))
        let flare = min(0.9, 0.75 + face.sneer * 0.12 + breathe * 0.06)
        return [Float(-1), 1].map { side in Spot(at: SCNVector3(side * 0.013, -0.013, 0.063), radius: 0.03, strength: flare) }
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
