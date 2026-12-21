import AVFoundation
import SceneKit

/// Records what's on screen (the camera picture with its filters, none of the buttons) to an MP4,
/// with sound if it's allowed. It draws the same scene a second time, straight into the video.
final class VideoRecorder {
    private let file: URL
    private let size: CGSize
    private let commands: MTLCommandQueue
    private let renderer: SCNRenderer
    private let writer: AVAssetWriter
    private let video: AVAssetWriterInput
    private let frames: AVAssetWriterInputPixelBufferAdaptor
    private var textures: CVMetalTextureCache?
    private var last = -Double.infinity  // render thread only

    private let audio: AVAssetWriterInput?
    var hasSound: Bool { audio != nil }
    /// The writer is only ever touched here, in order.
    private let queue = DispatchQueue(label: "video")
    private var started = false
    private var stopped = false

    init(view: SCNView, sound: Bool) throws {
        guard let device = view.device, let commands = device.makeCommandQueue() else { throw CocoaError(.featureUnsupported) }
        self.commands = commands
        // The screen's shape, no longer than 1920, in even numbers.
        let shrink = 1920 / max(view.bounds.width, view.bounds.height)
        size = CGSize(width: (view.bounds.width * shrink / 2).rounded() * 2, height: (view.bounds.height * shrink / 2).rounded() * 2)

        renderer = SCNRenderer(device: device)
        renderer.scene = view.scene
        renderer.autoenablesDefaultLighting = view.autoenablesDefaultLighting

        file = VideoFiles.new()
        writer = try AVAssetWriter(outputURL: file, fileType: .mp4)
        video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: size.width, AVVideoHeightKey: size.height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 8_000_000],
        ])
        video.expectsMediaDataInRealTime = true
        frames = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: size.width, kCVPixelBufferHeightKey as String: size.height,
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ])
        writer.add(video)
        if sound {
            let track = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 96_000,
            ])
            track.expectsMediaDataInRealTime = true
            writer.add(track)
            audio = track
        } else {
            audio = nil
        }
        CVMetalTextureCacheCreate(nil, nil, device, nil, &textures)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    }

    /// Bends the next pictures the way the screen's are. SceneKit's render thread.
    func use(_ bends: [Bend], aspect: Float) {
        if renderer.technique == nil { renderer.technique = ScreenBend.makeTechnique() }
        ScreenBend.set(bends, aspect: aspect, on: renderer)
    }

    /// Paints the camera picture under the next pictures (CameraBackdrop). SceneKit's render thread.
    func use(_ picture: CameraBackdrop.Picture?) {
        if renderer.technique == nil { renderer.technique = ScreenBend.makeTechnique() }
        ScreenBend.set(picture, linear: true, on: renderer)  // it draws into .bgra8Unorm_srgb
    }

    /// Adds the picture the view has just drawn. SceneKit's render thread.
    func add(from view: SCNSceneRenderer, at time: TimeInterval) {
        let now = CMClockGetTime(CMClockGetHostTimeClock())
        // 30 a second is plenty, and leaves the phone time to draw.
        guard now.seconds - last > 1 / 33, let pool = frames.pixelBufferPool, let textures else { return }
        last = now.seconds

        var made: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
        guard let picture = made else { return }
        var wrapped: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(nil, textures, picture, nil, .bgra8Unorm_srgb, Int(size.width), Int(size.height), 0, &wrapped)
        guard let wrapped, let texture = CVMetalTextureGetTexture(wrapped), let command = commands.makeCommandBuffer() else { return }

        renderer.pointOfView = view.pointOfView

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        pass.colorAttachments[0].storeAction = .store
        renderer.render(atTime: time, viewport: CGRect(origin: .zero, size: size), commandBuffer: command, passDescriptor: pass)
        command.addCompletedHandler { [self] _ in
            _ = wrapped  // keeps the picture alive until it's drawn
            queue.async { self.write(picture, at: now) }
        }
        command.commit()
    }

    private func write(_ picture: CVPixelBuffer, at time: CMTime) {
        guard !stopped, writer.status == .writing else { return }
        if !started {
            writer.startSession(atSourceTime: time)
            started = true
        }
        if video.isReadyForMoreMediaData { frames.append(picture, withPresentationTime: time) }
    }

    /// Adds a bit of sound, from the microphone.
    func hear(_ sample: CMSampleBuffer) {
        queue.async { [self] in
            guard started, !stopped, writer.status == .writing, let audio, audio.isReadyForMoreMediaData else { return }
            audio.append(sample)
        }
    }

    /// Finishes the file and hands it over on the main thread, or nil if there's nothing in it.
    func stop(_ done: @escaping (URL?) -> Void) {
        queue.async { [self] in
            guard !stopped else { return }
            stopped = true
            guard started, writer.status == .writing else {
                writer.cancelWriting()
                DispatchQueue.main.async { done(nil) }
                return
            }
            video.markAsFinished()
            audio?.markAsFinished()
            writer.finishWriting { [self] in
                let good = writer.status == .completed
                DispatchQueue.main.async { done(good ? self.file : nil) }
            }
        }
    }
}

/// Where a video waits until it's saved or shared. Emptied when Blarf starts and before each new one.
enum VideoFiles {
    private static let folder = FileManager.default.temporaryDirectory.appendingPathComponent("videos")

    static func new() -> URL {
        forget()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("Blarf \(Int(Date().timeIntervalSince1970)).mp4")
    }

    static func forget() {
        try? FileManager.default.removeItem(at: folder)
    }
}
