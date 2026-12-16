import ARKit
import UIKit

/// The person's skin and eyebrow colors, for a bald head or a beard that matches. Read from a few
/// points of the camera picture, on the phone, and followed slowly so they don't flicker.
final class FaceColors {
    private(set) var skin = UIColor(red: 0.88, green: 0.7, blue: 0.59, alpha: 1)
    private(set) var hair = UIColor(red: 0.27, green: 0.18, blue: 0.13, alpha: 1)

    private var lastSkin: SIMD3<Float>?
    private var lastHair: SIMD3<Float>?
    private var frame = 0

    // The face's mesh points nearest these places, worked out once: the mesh never changes.
    private var skinPoints: [Int] = []
    private var browPoints: [Int] = []

    /// Looks at the camera's latest picture, every few frames.
    func look(at face: Face, in camera: ARFrame?) {
        frame += 1
        guard frame % 6 == 1, let camera else { return }
        let picture = camera.capturedImage
        guard CVPixelBufferGetPlaneCount(picture) == 2, CVPixelBufferLockBaseAddress(picture, .readOnly) == kCVReturnSuccess else { return }
        defer { CVPixelBufferUnlockBaseAddress(picture, .readOnly) }
        guard let luma = CVPixelBufferGetBaseAddressOfPlane(picture, 0)?.assumingMemoryBound(to: UInt8.self),
              let chroma = CVPixelBufferGetBaseAddressOfPlane(picture, 1)?.assumingMemoryBound(to: UInt8.self) else { return }
        let width = CVPixelBufferGetWidth(picture), height = CVPixelBufferGetHeight(picture)
        let lumaRow = CVPixelBufferGetBytesPerRowOfPlane(picture, 0), chromaRow = CVPixelBufferGetBytesPerRowOfPlane(picture, 1)
        look(at: face) { point in
            let world = face.transform * SIMD4(point, 1)
            let at = camera.camera.projectPoint(SIMD3(world.x, world.y, world.z), orientation: .landscapeRight,
                                                viewportSize: CGSize(width: width, height: height))
            guard at.x >= 0, at.y >= 0, Int(at.x) < width, Int(at.y) < height else { return nil }
            let x = Int(at.x), y = Int(at.y)
            let l = Float(luma[y * lumaRow + x])
            let blue = Float(chroma[y / 2 * chromaRow + x / 2 * 2]) - 128, red = Float(chroma[y / 2 * chromaRow + x / 2 * 2 + 1]) - 128
            let color = SIMD3(l + 1.402 * red, l - 0.344 * blue - 0.714 * red, l + 1.772 * blue) / 255
            return simd_clamp(color, SIMD3(repeating: 0), SIMD3(repeating: 1))
        }
    }

    /// `color` gives the picture's color at a point in face space, or nil if that's outside it.
    func look(at face: Face, color: (SIMD3<Float>) -> SIMD3<Float>?) {
        guard !face.vertices.isEmpty else { return }
        if skinPoints.isEmpty { findPoints(on: face) }
        func colors(_ points: [Int]) -> [SIMD3<Float>] { points.compactMap { color(face.vertices[$0]) }.sorted { $0.sum() < $1.sum() } }
        // The middling ones for skin, so hair, glasses and shine don't count; the darkest for eyebrows.
        let faceColors = colors(skinPoints), browColors = colors(browPoints)
        skin = follow(&lastSkin, Array(faceColors.dropFirst(faceColors.count / 3).dropLast(faceColors.count / 4)), else: skin)
        hair = follow(&lastHair, Array(browColors.prefix(browColors.count / 2)), else: hair)
    }

    private func follow(_ last: inout SIMD3<Float>?, _ colors: [SIMD3<Float>], else old: UIColor) -> UIColor {
        guard !colors.isEmpty else { return old }
        let now = colors.reduce(SIMD3<Float>.zero, +) / Float(colors.count)
        let next = last.map { $0 + (now - $0) * 0.3 } ?? now
        last = next
        return UIColor(red: CGFloat(next.x), green: CGFloat(next.y), blue: CGFloat(next.z), alpha: 1)
    }

    private func findPoints(on face: Face) {
        func nearest(_ places: [(Float, Float)]) -> [Int] {
            places.compactMap { x, y in
                func distance(_ i: Int) -> Float { hypot(face.vertices[i].x - x, face.vertices[i].y - y) }
                return face.vertices.indices.min { distance($0) < distance($1) }
            }
        }
        let eye = (face.leftEye.y + face.rightEye.y) / 2
        // Out from the middle of the face, and up from the eyes.
        let onSkin: [(Float, Float)] = [(0.012, 0.036), (0.022, 0.038), (0.034, -0.035), (0.04, -0.042), (0.028, -0.045)]
        var skinPlaces: [(Float, Float)] = [(0, eye + 0.022), (0, eye + 0.035)]
        var browPlaces: [(Float, Float)] = []
        for side: Float in [-1, 1] {
            for (out, up) in onSkin { skinPlaces.append((side * out, eye + up)) }
            for out: Float in [0.018, 0.026, 0.034, 0.042] {
                for up: Float in [0.018, 0.022, 0.026] { browPlaces.append((side * out, eye + up)) }
            }
        }
        skinPoints = nearest(skinPlaces)
        browPoints = nearest(browPlaces)
    }
}
