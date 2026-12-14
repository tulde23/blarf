// Finds the faces in a photo with Vision on a Mac and prints their landmark outlines as JSON, for
// testing photo filters in the iOS simulator (whose Vision returns bad landmarks). See
// Blarf/PhotoMode/PhotoTest.swift.
//
//     swiftc -O store/face-landmarks.swift -o face-landmarks
//     ./face-landmarks photo.jpg > photo.json
import AppKit
import Vision

let url = URL(fileURLWithPath: CommandLine.arguments[1])
guard let image = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    FileHandle.standardError.write("can't read \(url.path)\n".data(using: .utf8)!)
    exit(1)
}
let size = CGSize(width: image.width, height: image.height)
let request = VNDetectFaceLandmarksRequest()
try VNImageRequestHandler(cgImage: image, orientation: .up).perform([request])

/// Image pixels, top-left origin, as [x, y] pairs.
func points(_ region: VNFaceLandmarkRegion2D?) -> [[Double]] {
    (region?.pointsInImage(imageSize: size) ?? []).map { [Double($0.x), Double(size.height - $0.y)] }
}

let faces: [[String: [[Double]]]] = (request.results ?? []).compactMap { face in
    guard let m = face.landmarks else { return nil }
    return ["leftEye": points(m.leftEye), "rightEye": points(m.rightEye), "nose": points(m.nose),
            "outerLips": points(m.outerLips), "innerLips": points(m.innerLips), "faceContour": points(m.faceContour)]
}
let json = try JSONSerialization.data(withJSONObject: faces, options: [.sortedKeys])
print(String(data: json, encoding: .utf8)!)
