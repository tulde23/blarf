import CoreGraphics
import CoreML
import UIKit
import Vision

/// One face found in a still photo, by Apple's Vision framework, on the phone. Pets too: see PhotoPets.
///
/// Photo filters draw in "face units": the origin halfway between the eyes, x toward the
/// picture's right-hand eye, y down the face, and 1 unit = the distance between the eyes. So a
/// prop drawn at (0, -1.6) sits on top of the head however big, small or tilted the face is.
struct PhotoFace {
    /// Halfway between the eyes, in image pixels (top-left origin).
    let origin: CGPoint
    /// The face's tilt, radians, clockwise in the image.
    let angle: CGFloat
    /// Pixels per face unit: the distance between the eyes.
    let scale: CGFloat

    // Landmarks, in face units.
    let leftEye: CGPoint
    let rightEye: CGPoint
    let nose: CGPoint
    let mouth: CGPoint
    let mouthWidth: CGFloat
    /// 0 closed to about 1 wide open.
    let mouthOpen: CGFloat
    /// The bottom of the chin, and an estimate of the top of the head.
    let chin: CGFloat
    let headTop: CGFloat
    /// Half the face's width at the cheeks.
    let halfWidth: CGFloat

    /// Face units to image pixels.
    var transform: CGAffineTransform {
        CGAffineTransform(translationX: origin.x, y: origin.y).rotated(by: angle).scaledBy(x: scale, y: scale)
    }

    func image(_ point: CGPoint) -> CGPoint { point.applying(transform) }

    /// Whether the other one is the same face, found again.
    func isSameFace(as other: PhotoFace) -> Bool {
        hypot(origin.x - other.origin.x, origin.y - other.origin.y) < max(scale, other.scale)
    }
}

enum PhotoFaces {
    /// Every person's and pet's face in an upright image (orientation .up), biggest first.
    static func find(in image: CGImage) throws -> [PhotoFace] {
        let pets = (try? PhotoPets.find(in: image)) ?? []
        // A furry face can pass for a person's too; what finds pets knows better.
        let people = try people(in: image).filter { person in !pets.contains { $0.isSameFace(as: person) } }
        return (people + pets).sorted { $0.scale > $1.scale }
    }

    /// The simulator has no Neural Engine ("Could not create inference context"): use the CPU.
    static func useCPUInSimulator(_ request: VNRequest) {
        #if targetEnvironment(simulator)
        if let cpu = MLComputeDevice.allComputeDevices.first(where: { device in
            if case .cpu = device { return true } else { return false }
        }) {
            for stage in (try? request.supportedComputeStageDevices)?.keys.map({ $0 }) ?? [] {
                request.setComputeDevice(cpu, for: stage)
            }
        }
        #endif
    }

    private static func people(in image: CGImage) throws -> [PhotoFace] {
        let request = VNDetectFaceLandmarksRequest()
        useCPUInSimulator(request)
        try VNImageRequestHandler(cgImage: image, orientation: .up).perform([request])
        let size = CGSize(width: image.width, height: image.height)
        return (request.results ?? []).compactMap { face(from: $0, in: size) }
    }

    private static func face(from observation: VNFaceObservation, in size: CGSize) -> PhotoFace? {
        guard let marks = observation.landmarks else { return nil }
        // Vision's points have their origin at the bottom left; flip to UIKit's top left.
        func points(_ region: VNFaceLandmarkRegion2D?) -> [CGPoint] {
            (region?.pointsInImage(imageSize: size) ?? []).map { CGPoint(x: $0.x, y: size.height - $0.y) }
        }
        return face(Landmarks(leftEye: points(marks.leftEye), rightEye: points(marks.rightEye),
                              nose: points(marks.nose), outerLips: points(marks.outerLips),
                              innerLips: points(marks.innerLips), faceContour: points(marks.faceContour)))
    }

    /// One face's landmark outlines, in image pixels with a top-left origin.
    struct Landmarks: Decodable {
        var leftEye: [CGPoint]
        var rightEye: [CGPoint]
        var nose: [CGPoint]
        var outerLips: [CGPoint]
        var innerLips: [CGPoint]
        var faceContour: [CGPoint]
    }

    static func face(_ marks: Landmarks) -> PhotoFace? {
        func middle(_ pts: [CGPoint]) -> CGPoint? {
            guard !pts.isEmpty else { return nil }
            let sum = pts.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
            return CGPoint(x: sum.x / CGFloat(pts.count), y: sum.y / CGFloat(pts.count))
        }

        guard var eyeA = middle(marks.leftEye), var eyeB = middle(marks.rightEye) else { return nil }
        if eyeA.x > eyeB.x { swap(&eyeA, &eyeB) }

        let dx = eyeB.x - eyeA.x, dy = eyeB.y - eyeA.y
        let scale = hypot(dx, dy)
        guard scale > 4 else { return nil }
        let origin = CGPoint(x: (eyeA.x + eyeB.x) / 2, y: (eyeA.y + eyeB.y) / 2)
        let angle = atan2(dy, dx)
        let toFace = CGAffineTransform(translationX: origin.x, y: origin.y).rotated(by: angle)
            .scaledBy(x: scale, y: scale).inverted()
        func unit(_ p: CGPoint) -> CGPoint { p.applying(toFace) }

        let nosePts = marks.nose.map(unit)
        let outer = marks.outerLips.map(unit)
        let inner = marks.innerLips.map(unit)
        let contour = marks.faceContour.map(unit)

        let nose = nosePts.max { $0.y < $1.y }.map { CGPoint(x: middle(nosePts)!.x, y: $0.y - 0.08) } ?? CGPoint(x: 0, y: 0.75)
        let mouth = middle(outer) ?? CGPoint(x: 0, y: 1.25)
        let mouthWidth = outer.isEmpty ? 0.9 : (outer.map(\.x).max()! - outer.map(\.x).min()!)
        let innerHeight = inner.isEmpty ? 0 : (inner.map(\.y).max()! - inner.map(\.y).min()!)
        let chin = contour.map(\.y).max() ?? 1.9
        let halfWidth = contour.isEmpty ? 1.05 : (contour.map(\.x).max()! - contour.map(\.x).min()!) / 2

        return PhotoFace(origin: origin, angle: angle, scale: scale,
                         leftEye: unit(eyeA), rightEye: unit(eyeB), nose: nose, mouth: mouth,
                         mouthWidth: max(0.5, mouthWidth),
                         mouthOpen: min(1, innerHeight / max(0.3, mouthWidth) * 2.5),
                         chin: max(1.4, chin), headTop: -max(1.4, chin) * 0.95,
                         halfWidth: max(0.8, halfWidth))
    }
}

extension UIImage {
    /// The picture redrawn upright and no bigger than `longest` pixels on its long side.
    func uprightCGImage(longest: CGFloat = 2400) -> CGImage? {
        let pixels = CGSize(width: size.width * scale, height: size.height * scale)
        let shrink = min(1, longest / max(pixels.width, pixels.height))
        let target = CGSize(width: (pixels.width * shrink).rounded(), height: (pixels.height * shrink).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }.cgImage
    }
}
