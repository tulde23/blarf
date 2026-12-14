#if DEBUG
import UIKit

/// Debug builds only: renders a photo through every photo filter and writes the results next to
/// it, so filters can be checked (and tuned) in the simulator without tapping through the app:
///
///     SIMCTL_CHILD_BLARF_PHOTO_TEST=/path/to/photo.jpg xcrun simctl launch booted com.blarf.app
///
/// Writes /path/to/photo-<filter>.png for each filter, then quits.
enum PhotoTest {
    static func runIfAsked() {
        guard let path = ProcessInfo.processInfo.environment["BLARF_PHOTO_TEST"] else { return }
        let url = URL(fileURLWithPath: path)
        guard let source = UIImage(contentsOfFile: path), let image = source.uprightCGImage() else {
            print("PhotoTest: can't read \(path)")
            exit(1)
        }
        // The simulator's Vision returns bad landmarks, so a test can bring its own, found on a Mac
        // (store/face-landmarks.swift writes them): BLARF_PHOTO_LANDMARKS=/path/to/photo.json
        let faces: [PhotoFace]
        if let json = ProcessInfo.processInfo.environment["BLARF_PHOTO_LANDMARKS"],
           let data = FileManager.default.contents(atPath: json),
           let marks = try? JSONDecoder().decode([PhotoFaces.Landmarks].self, from: data) {
            faces = marks.compactMap(PhotoFaces.face)
        } else {
            do { faces = try PhotoFaces.find(in: image) } catch {
                print("PhotoTest: face finding failed: \(error)")
                faces = []
            }
        }
        print("PhotoTest: \(faces.count) face(s) in \(url.lastPathComponent), \(image.width)x\(image.height)")
        for f in faces {
            print("PhotoTest:   eyes at \(f.origin), \(Int(f.scale)) px apart, tilt \(f.angle); nose \(f.nose) mouth \(f.mouth) open \(f.mouthOpen) chin \(f.chin) half \(f.halfWidth)")
        }
        let stem = url.deletingPathExtension().lastPathComponent
        for filter in PhotoCatalog.all {
            let out = PhotoRender.apply(filter, to: image, faces: faces)
            let file = url.deletingLastPathComponent().appendingPathComponent("\(stem)-\(filter.id).png")
            try? out.pngData()?.write(to: file)
        }
        print("PhotoTest: done")
        exit(0)
    }
}
#endif
