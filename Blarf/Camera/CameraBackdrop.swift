import ARKit
import SceneKit
import CoreVideo

/// The camera picture, ready for the screen pass (Warp.metal) to paint under everything SceneKit drew.
///
/// From iOS 27, ARSCNView shows the camera as a layer of its own under SceneKit's drawing instead of
/// drawing it into the scene. Then the funhouse filters had no face to bend, and snapshots and videos
/// had no camera picture. Painting it in the screen pass puts it back; where SceneKit already drew
/// the camera (older iOS), the picture there is opaque and this changes nothing.
final class CameraBackdrop {
    /// One camera frame: its brightness and colour planes, and where it sits on screen.
    struct Picture {
        let luma: MTLTexture
        let chroma: MTLTexture
        /// From a spot on screen (0...1 from the top-left) to the same spot in the camera image:
        /// image = (a·x + c·y + tx, b·x + d·y + ty), packed as (a, b, c, d) and (tx, ty).
        let place: CGAffineTransform
    }

    private var cache: CVMetalTextureCache?
    private var device: MTLDevice?
    /// The last few frames' textures, kept alive while the GPU may still be reading them.
    private var recent: [[CVMetalTexture]] = []

    /// The picture of `frame` as it's shown on a screen of `screen` points. Render thread only.
    func picture(of frame: ARFrame, screen: CGSize, device: MTLDevice) -> Picture? {
        guard screen.width > 0, screen.height > 0 else { return nil }
        if cache == nil || self.device !== device {
            CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
            self.device = device
        }
        guard let cache else { return nil }
        let image = frame.capturedImage
        guard CVPixelBufferGetPlaneCount(image) >= 2 else { return nil }

        func plane(_ index: Int, _ format: MTLPixelFormat) -> (CVMetalTexture, MTLTexture)? {
            var made: CVMetalTexture?
            CVMetalTextureCacheCreateTextureFromImage(nil, cache, image, nil, format,
                                                      CVPixelBufferGetWidthOfPlane(image, index),
                                                      CVPixelBufferGetHeightOfPlane(image, index), index, &made)
            guard let made, let texture = CVMetalTextureGetTexture(made) else { return nil }
            return (made, texture)
        }
        guard let luma = plane(0, .r8Unorm), let chroma = plane(1, .rg8Unorm) else { return nil }
        recent.append([luma.0, chroma.0])
        if recent.count > 4 { recent.removeFirst() }

        // ARKit's display transform goes from the image to the screen, matching what ARSCNView
        // shows as it is: no extra flip (checked against the tracked face on an iPhone 14).
        let place = frame.displayTransform(for: .portrait, viewportSize: screen).inverted()
        return Picture(luma: luma.1, chroma: chroma.1, place: place)
    }
}
