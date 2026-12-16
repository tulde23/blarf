#if DEBUG
import ARKit
import SceneKit

/// Debug builds only: a photo and the face in it, in place of the camera. The simulator can't track
/// faces, so this is how filters are checked there and how store screenshots are taken
/// (store/capture_ios.py):
///
///     SIMCTL_CHILD_BLARF_STAND_IN=/path/to/folder xcrun simctl launch booted com.blarf.app
///
/// The folder holds face.jpg (already mirrored, like the front camera) and face.json, which
/// Android's FilterTestActivity writes. SIMCTL_CHILD_BLARF_ACT="jawOpen=0.8,mouthSmileLeft=0.5"
/// fakes expressions, BLARF_WEAR="googly,fancy" starts with those filters on, BLARF_AMOUNT=0.9 sets
/// the last one's slider, BLARF_PHOTO_WEAR picks the photo editor's filter, and BLARF_SCENE does
/// something by itself (ContentView.playScene).
struct StandIn {
    let picture: UIImage
    let face: Face
    /// The photo's vertical field of view, in degrees, as the face finder takes it to be.
    static let fieldOfView: CGFloat = 63

    static let wanted: StandIn? = {
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["BLARF_STAND_IN"] else { return nil }
        let folder = URL(fileURLWithPath: path)
        guard let picture = UIImage(contentsOfFile: folder.appendingPathComponent("face.jpg").path),
              let data = try? Data(contentsOf: folder.appendingPathComponent("face.json")),
              let found = try? JSONDecoder().decode(Found.self, from: data) else {
            print("StandIn: can't read \(path)")
            return nil
        }
        var face = found.face(acting: environment["BLARF_ACT"] ?? "")
        let colors = FaceColors()
        if let read = pixels(of: picture) { colors.look(at: face) { read(face.transform * SIMD4($0, 1)) } }
        face.skin = colors.skin
        face.hair = colors.hair
        return StandIn(picture: picture, face: face)
    }()

    /// The filters to start with, if the launch asked for any.
    static let wearing = (ProcessInfo.processInfo.environment["BLARF_WEAR"] ?? "").split(separator: ",").map(String.init)

    static let amount = ProcessInfo.processInfo.environment["BLARF_AMOUNT"].flatMap(Double.init)
    static let scene = ProcessInfo.processInfo.environment["BLARF_SCENE"] ?? ""

    private struct Found: Decodable {
        var transform: [Float]  // face space to camera space, column by column
        var vertices: [Float]
        var triangles: [Int16]
        var leftEye: [Float]
        var rightEye: [Float]
        var expressions: [String: Float]

        func face(acting: String) -> Face {
            func column(_ c: Int) -> SIMD4<Float> { SIMD4(transform[c * 4], transform[c * 4 + 1], transform[c * 4 + 2], transform[c * 4 + 3]) }
            var shapes = expressions
            for part in acting.split(separator: ",") {
                let pair = part.split(separator: "=")
                if pair.count == 2 { shapes[String(pair[0])] = Float(pair[1]) }
            }
            // ARKit's names are MediaPipe's, with "_L" and "_R" for most of the sides.
            func name(_ plain: String) -> ARFaceAnchor.BlendShapeLocation {
                for (word, letter) in [("Left", "_L"), ("Right", "_R")]
                where plain.hasSuffix(word) && !["jawLeft", "jawRight", "mouthLeft", "mouthRight"].contains(plain) {
                    return .init(rawValue: String(plain.dropLast(word.count)) + letter)
                }
                return .init(rawValue: plain)
            }
            return Face(
                transform: simd_float4x4(column(0), column(1), column(2), column(3)),
                vertices: stride(from: 0, to: vertices.count, by: 3).map { SIMD3(vertices[$0], vertices[$0 + 1], vertices[$0 + 2]) },
                triangles: triangles,
                leftEye: SCNVector3(leftEye[0], leftEye[1], leftEye[2]), rightEye: SCNVector3(rightEye[0], rightEye[1], rightEye[2]),
                expressions: Dictionary(shapes.map { (name($0.key), $0.value) }, uniquingKeysWith: { $1 }))
        }
    }

    /// The photo's color where a point in camera space lands on it.
    private static func pixels(of picture: UIImage) -> ((SIMD4<Float>) -> SIMD3<Float>?)? {
        guard let image = picture.cgImage else { return nil }
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        guard let canvas = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                     space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        canvas.flush()
        let copy = canvas.data.map { Array(UnsafeRawBufferPointer(start: $0, count: width * height * 4)) } ?? bytes
        let focal = 1 / tan(Float(fieldOfView) * .pi / 360)
        return { p in
            let x = Int((p.x / -p.z * focal * Float(height) / Float(width) + 1) / 2 * Float(width))
            let y = Int((1 - p.y / -p.z * focal) / 2 * Float(height))
            guard x >= 0, y >= 0, x < width, y < height else { return nil }
            let i = (y * width + x) * 4
            return SIMD3(Float(copy[i]), Float(copy[i + 1]), Float(copy[i + 2])) / 255
        }
    }

    /// The photo, cut to the screen's shape.
    func background(for screen: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: screen).image { _ in
            let grow = max(screen.width / picture.size.width, screen.height / picture.size.height)
            let size = CGSize(width: picture.size.width * grow, height: picture.size.height * grow)
            picture.draw(in: CGRect(x: (screen.width - size.width) / 2, y: (screen.height - size.height) / 2, width: size.width, height: size.height))
        }
    }
}
#endif
