#if DEBUG
import UIKit

/// Debug builds only: renders a photo through every photo filter and writes the results next to
/// it, so filters can be checked (and tuned) in the simulator without tapping through the app:
///
///     SIMCTL_CHILD_BLARF_PHOTO_TEST=/path/to/photo.jpg xcrun simctl launch booted com.blarf.app
///
/// Writes /path/to/photo-<filter>.png for each filter (warps at both ends of the slider too) and
/// one with three filters at once, then quits.
enum PhotoTest {
    static func runIfAsked() {
        guard let path = ProcessInfo.processInfo.environment["BLARF_PHOTO_TEST"] else { return }
        let url = URL(fileURLWithPath: path)
        guard let source = UIImage(contentsOfFile: path), let image = source.uprightCGImage() else {
            print("PhotoTest: can't read \(path)")
            exit(1)
        }
        let faces: [PhotoFace]
        do { faces = try broughtFaces ?? PhotoFaces.find(in: image) } catch {
            print("PhotoTest: face finding failed: \(error)")
            faces = []
        }
        print("PhotoTest: \(faces.count) face(s) in \(url.lastPathComponent), \(image.width)x\(image.height)")
        for f in faces {
            print("PhotoTest:   eyes at \(f.origin), \(Int(f.scale)) px apart, tilt \(f.angle); nose \(f.nose) mouth \(f.mouth) open \(f.mouthOpen) chin \(f.chin) half \(f.halfWidth)")
        }
        let stem = url.deletingPathExtension().lastPathComponent
        func save(_ filters: [(filter: PhotoFilter, amount: Double)], as name: String) {
            let out = PhotoRender.apply(filters, to: image, faces: faces)
            try? out.pngData()?.write(to: url.deletingLastPathComponent().appendingPathComponent("\(stem)-\(name).png"))
        }
        for filter in PhotoCatalog.all {
            save([(filter, Strength.normal)], as: filter.id)
            if filter.isWarp {
                save([(filter, 0)], as: "\(filter.id)-least")
                save([(filter, 1)], as: "\(filter.id)-most")
            }
        }
        save(["cool", "bighead", "royal"].map { (PhotoCatalog.filter(id: $0), 1) }, as: "stack")
        print("PhotoTest: done")
        exit(0)
    }

    /// The simulator's Vision returns bad landmarks, so a test can bring its own, found on a Mac
    /// (store/face-landmarks.swift writes them): BLARF_PHOTO_LANDMARKS=/path/to/photo.json
    static var broughtFaces: [PhotoFace]? {
        guard let json = ProcessInfo.processInfo.environment["BLARF_PHOTO_LANDMARKS"],
              let data = FileManager.default.contents(atPath: json),
              let marks = try? JSONDecoder().decode([PhotoFaces.Landmarks].self, from: data) else { return nil }
        return marks.compactMap(PhotoFaces.face)
    }
}
#endif
