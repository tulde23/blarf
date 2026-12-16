import CoreGraphics
import Vision

/// Cats and dogs in a still photo, found by Apple's Vision framework, on the phone. A pet comes
/// back as a PhotoFace like a person's, so every photo filter works on it.
enum PhotoPets {
    /// Vision wants to see some room around the animal: without a border it misses close-ups of
    /// cats. Border on each side, as a part of the photo's longer side.
    private static let border: CGFloat = 0.25
    private static let sure: Float = 0.4

    static func find(in image: CGImage) throws -> [PhotoFace] {
        let whole = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        // The whole photo, then closer looks at overlapping corners of it, which find a pet that's
        // only part of the photo, such as one being held.
        let corner = CGSize(width: whole.width * 0.6, height: whole.height * 0.6)
        let corners = [0, 1].flatMap { row in
            [0, 1].map { column in
                CGRect(origin: CGPoint(x: (whole.width - corner.width) * CGFloat(column),
                                       y: (whole.height - corner.height) * CGFloat(row)), size: corner).integral
            }
        }
        var found: [PhotoFace] = []
        for part in [whole] + corners {
            for face in try look(at: part.intersection(whole), of: image)
            where !found.contains(where: { $0.isSameFace(as: face) }) {
                found.append(face)
            }
        }
        return found
    }

    /// The pets in one part of the photo, in the whole photo's pixels.
    private static func look(at part: CGRect, of image: CGImage) throws -> [PhotoFace] {
        guard let image = image.cropping(to: part) else { return [] }
        let width = part.width, height = part.height
        // It looks at a small copy anyway.
        let shrink = min(1, 1280 / max(width, height))
        let edge = max(width, height) * border
        let padded = CGSize(width: ((width + 2 * edge) * shrink).rounded(), height: ((height + 2 * edge) * shrink).rounded())
        guard let canvas = CGContext(data: nil, width: Int(padded.width), height: Int(padded.height), bitsPerComponent: 8,
                                     bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return [] }
        canvas.setFillColor(CGColor(gray: 0.5, alpha: 1))
        canvas.fill(CGRect(origin: .zero, size: padded))
        canvas.draw(image, in: CGRect(x: edge * shrink, y: edge * shrink, width: width * shrink, height: height * shrink))
        guard let roomy = canvas.makeImage() else { return [] }

        let request = VNDetectAnimalBodyPoseRequest()
        PhotoFaces.useCPUInSimulator(request)
        try VNImageRequestHandler(cgImage: roomy, orientation: .up).perform([request])
        return (request.results ?? []).compactMap { pet in
            func point(_ joint: VNAnimalBodyPoseObservation.JointName) -> CGPoint? {
                guard let p = try? pet.recognizedPoint(joint), p.confidence > sure else { return nil }
                return CGPoint(x: part.minX + p.location.x * padded.width / shrink - edge,
                               y: part.minY + (1 - p.location.y) * padded.height / shrink - edge)
            }
            guard let a = point(.leftEye), let b = point(.rightEye), let nose = point(.nose) else { return nil }
            return face(eyes: (a, b), nose: nose)
        }
    }

    /// A pet's face from its eyes and nose, in image pixels. The same sums as Android's PhotoPets.kt.
    static func face(eyes: (CGPoint, CGPoint), nose: CGPoint) -> PhotoFace? {
        var (left, right) = eyes.0.x <= eyes.1.x ? eyes : (eyes.1, eyes.0)
        let origin = CGPoint(x: (left.x + right.x) / 2, y: (left.y + right.y) / 2)
        let apart = hypot(right.x - left.x, right.y - left.y)
        let muzzle = hypot(nose.x - origin.x, nose.y - origin.y)
        // From the side the eyes are close together, so the muzzle says how big the head is.
        let scale = max(apart, muzzle * 0.75)
        guard scale > 4, apart > 1 else { return nil }
        // The nose is below the eyes, whichever way up the pet is lying.
        let below = ((right.x - left.x) * (nose.y - origin.y) - (right.y - left.y) * (nose.x - origin.x)) / apart
        if below < -0.35 * scale { swap(&left, &right) }
        var angle = atan2(right.y - left.y, right.x - left.x)
        // Two eyes nearly on top of each other don't say much about the head's tilt.
        if abs(angle) < .pi / 2 { angle *= min(1, apart / scale / 0.6) }

        let toFace = CGAffineTransform(translationX: origin.x, y: origin.y).rotated(by: angle)
            .scaledBy(x: scale, y: scale).inverted()
        let tip = nose.applying(toFace)
        return PhotoFace(origin: origin, angle: angle, scale: scale,
                         leftEye: left.applying(toFace), rightEye: right.applying(toFace),
                         nose: tip, mouth: CGPoint(x: tip.x * 0.9, y: tip.y + 0.35),
                         mouthWidth: 0.7, mouthOpen: 0,
                         chin: max(1.2, tip.y + 0.7), headTop: -1.0, halfWidth: 1.0)
    }
}
