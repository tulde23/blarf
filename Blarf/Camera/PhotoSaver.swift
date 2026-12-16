import Photos
import UIKit

/// Saves to the photo library. Asks only to add to it, never to read it.
enum PhotoSaver {
    enum Failure: Error { case notAllowed }

    static func save(_ taken: Taken) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw Failure.notAllowed }
        try await PHPhotoLibrary.shared().performChanges {
            switch taken {
            case .photo(let image): PHAssetChangeRequest.creationRequestForAsset(from: image)
            case .video(let file, _): PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: file)
            }
        }
    }
}
