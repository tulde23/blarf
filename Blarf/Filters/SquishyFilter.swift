import ARKit
import SceneKit

/// Drag your face on the screen and it stretches like putty. Each drag is pinned to the face, so
/// a pulled-out nose stays pulled out as you move. Reset snaps it back.
///
/// The finger arrives on the main thread (ContentView's drag gesture); everything else happens on
/// the render thread: the finger is turned into a point on the face, long drags are chopped into
/// short strokes (the smear looks right only for short ones), and every frame each stroke is put
/// back on screen for the squish pass in Camera/Warp.metal.
final class SquishyFilter: FaceFilter {
    init() {
        super.init(id: "squishy", name: "Squishy", icon: "🫠")
    }

    override var isBendy: Bool { true }

    // MARK: Main thread

    func fingerDown(at point: CGPoint) {
        lock.lock(); finger = point; fingerIsNew = true; lock.unlock()
    }

    func fingerMoved(to point: CGPoint) {
        lock.lock(); finger = point; lock.unlock()
    }

    func fingerUp() {
        lock.lock(); finger = nil; lock.unlock()
    }

    func reset() {
        lock.lock(); resetAsked = true; lock.unlock()
    }

    // MARK: Render thread

    override func bend(face: Face, node: SCNNode, renderer: SCNSceneRenderer, screen: CGSize) -> Bend? {
        lock.lock()
        let finger = finger, isNew = fingerIsNew, wipe = resetAsked
        fingerIsNew = false
        resetAsked = false
        lock.unlock()

        if wipe {
            strokes.removeAll()
            current = nil
        }

        if let finger, face.isTracked, let point = facePoint(finger, node: node, renderer: renderer) {
            if isNew || current == nil {
                if let done = current { keep(done) }
                current = Stroke(from: point, to: point)
            } else if var stroke = current {
                stroke.to = point
                if distance(stroke.from, stroke.to) > Self.radius * 0.6 {
                    keep(stroke)
                    stroke = Stroke(from: point, to: point)
                }
                current = stroke
            }
        } else if let done = current {
            keep(done)
            current = nil
        }

        guard face.isTracked else { return nil }
        let all = (strokes + (current.map { [$0] } ?? [])).suffix(Self.slots)
        return .smears(all.map { stroke in
            let (x, y, radius) = WarpFilter.onScreen(stroke.to, radius: Self.radius, node: node, renderer: renderer, screen: screen)
            let (fromX, fromY, _) = WarpFilter.onScreen(stroke.from, radius: 0, node: node, renderer: renderer, screen: screen)
            return (at: SCNVector4(x, y, radius, 1), move: SCNVector4(x - fromX, y - fromY, 0, 0))
        })
    }

    // MARK: Inside

    /// A short drag across the face, in face space.
    private struct Stroke {
        var from: SCNVector3
        var to: SCNVector3
    }

    /// How many strokes stay on the face; the oldest springs back when there are more.
    private static let slots = ScreenBend.smearSlots
    /// The finger's reach on the face, in meters.
    private static let radius: Float = 0.035

    private let lock = NSLock()
    // Guarded by `lock`.
    private var finger: CGPoint?
    private var fingerIsNew = false
    private var resetAsked = false
    // Render thread only.
    private var strokes: [Stroke] = []
    private var current: Stroke?

    private func keep(_ stroke: Stroke) {
        guard distance(stroke.from, stroke.to) > 0.001 else { return }
        strokes.append(stroke)
        if strokes.count > Self.slots { strokes.removeFirst(strokes.count - Self.slots) }
    }

    private func distance(_ a: SCNVector3, _ b: SCNVector3) -> Float {
        hypot(a.x - b.x, a.y - b.y)
    }

    /// Where a point on the screen lands on the face, taken as a flat plane just in front of the
    /// cheeks (z = 5 cm in face space).
    private func facePoint(_ point: CGPoint, node: SCNNode, renderer: SCNSceneRenderer) -> SCNVector3? {
        let near = node.convertPosition(renderer.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 0)), from: nil)
        let far = node.convertPosition(renderer.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 1)), from: nil)
        let dz = far.z - near.z
        guard abs(dz) > 1e-6 else { return nil }
        let t = (0.05 - near.z) / dz
        guard t > 0 else { return nil }
        return SCNVector3(near.x + (far.x - near.x) * t, near.y + (far.y - near.y) * t, 0.05)
    }
}
