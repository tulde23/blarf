import Photos
import UIKit

/// Saves to the photo library. Asks only to add photos, never to read the library.
enum PhotoSaver {
    enum Failure: Error { case notAllowed }

    static func save(_ image: UIImage) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw Failure.notAllowed }
        try await PHPhotoLibrary.shared().performChanges {
            _ = PHAssetChangeRequest.creationRequestForAsset(from: image)
        }
    }
}
