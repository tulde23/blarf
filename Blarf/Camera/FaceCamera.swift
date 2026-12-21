import ARKit
import SceneKit
import SwiftUI

/// The front camera with face tracking, and the filters drawn on the face.
@MainActor
final class FaceCamera: ObservableObject {
    /// Something the person needs to fix (the camera turned off in Settings), or nil.
    @Published private(set) var problem: String?

    /// Face tracking needs the TrueDepth camera (iPhone X and later).
    let isSupported: Bool

    /// The picture, inside a holder that keeps the filters told of its size.
    let view = CameraHolder()
    private let arView: ARSCNView?  // nil for a stand-in
    private let sceneView: SCNView
    private let director = FilterDirector()
    private var recorder: VideoRecorder?
    private var running = false

    init() {
        var supported = ARFaceTrackingConfiguration.isSupported
        var made: SCNView?
        #if DEBUG
        if let standIn = StandIn.wanted {
            supported = true
            made = director.pretend(standIn)
        }
        #endif
        isSupported = supported
        if let made {
            sceneView = made
            arView = nil
        } else {
            let ar = ARSCNView(frame: .zero)
            ar.delegate = director
            ar.automaticallyUpdatesLighting = true
            sceneView = ar
            arView = ar
        }
        sceneView.autoenablesDefaultLighting = true
        view.hold(sceneView) { [director] size in director.screen = size }
        director.onCameraLive = { [weak self] in
            DispatchQueue.main.async { self?.cameraLive() }
        }
        director.onProblem = { [weak self] message in
            DispatchQueue.main.async { self?.problem = message }
        }
    }

    func start() {
        guard isSupported else { return }
        problem = nil
        running = true
        run(sound: false, options: [.resetTracking, .removeExistingAnchors])
    }

    private func run(sound: Bool, options: ARSession.RunOptions = []) {
        guard running, let arView else { return }
        let config = ARFaceTrackingConfiguration()
        config.isLightEstimationEnabled = true
        config.maximumNumberOfTrackedFaces = 1
        config.providesAudioData = sound  // the microphone is on only while a video records
        arView.session.run(config, options: options)
    }

    func pause() {
        running = false
        arView?.session.pause()
    }

    /// Puts these filters on, all at once.
    func use(_ filters: [FaceFilter]) {
        wanted = filters
        // Once the camera is drawing, the screen pass stays on: it paints the camera picture
        // (CameraBackdrop). Not before: on iOS 27 SceneKit crashes if ARSCNView has the pass before
        // its first camera frame.
        let pass = isCameraLive || filters.contains { $0.isBendy }
        if pass != (sceneView.technique != nil) { sceneView.technique = pass ? ScreenBend.makeTechnique() : nil }
        director.use(filters)
    }

    private var wanted: [FaceFilter] = []
    private var isCameraLive = false

    private func cameraLive() {
        guard !isCameraLive else { return }
        isCameraLive = true
        use(wanted)
    }

    /// What's on screen right now: the camera image with the filters, mirrored like a selfie.
    func snapshot() -> UIImage {
        // A snapshot is drawn in pixels, not points, so the face would seem to be somewhere else:
        // keep the bends from the last frame on screen.
        director.holdsBends = true
        defer { director.holdsBends = false }
        return sceneView.snapshot()
    }

    /// Starts a video of what `snapshot` would show.
    func startRecording(sound: Bool) throws {
        let sound = sound && arView != nil
        let recorder = try VideoRecorder(view: sceneView, sound: sound)
        self.recorder = recorder
        if sound { run(sound: true) }
        director.recorder = recorder
    }

    /// Ends the video and hands it over, or nil if it didn't work. Does nothing if none is running.
    func stopRecording(_ done: @escaping (URL?) -> Void) {
        guard let recorder else { return }
        self.recorder = nil
        director.recorder = nil
        recorder.stop { [weak self] file in
            if recorder.hasSound { self?.run(sound: false) }
            done(file)
        }
    }
}

/// Puts the chosen filters on the tracked face. Runs on SceneKit's render thread.
private final class FilterDirector: NSObject, ARSCNViewDelegate {
    var onProblem: ((String) -> Void)?
    /// Called (on the render thread) once the camera has drawn a frame.
    var onCameraLive: (() -> Void)?
    private var saidLive = false

    private let lock = NSLock()
    private var wanted: [FaceFilter] = []

    // Touched only on the render thread.
    private var shown: [(filter: FaceFilter, props: SCNNode)] = []
    private let colors = FaceColors()

    func use(_ filters: [FaceFilter]) {
        locked { wanted = filters }
    }

    /// The camera view's size in points, kept up to date from the main thread.
    var screen: CGSize {
        get { locked { screenSize } }
        set { locked { screenSize = newValue } }
    }
    private var screenSize = CGSize.zero

    /// Leave the picture bent as it is for now. Set from the main thread.
    var holdsBends: Bool {
        get { locked { holding } }
        set { locked { holding = newValue } }
    }
    private var holding = false

    /// The video being made, if one is. Set from the main thread.
    var recorder: VideoRecorder? {
        get { locked { video } }
        set { locked { video = newValue } }
    }
    private var video: VideoRecorder?

    private func locked<T>(_ work: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return work()
    }

    /// Dresses the face under `node`.
    private func dress(_ node: SCNNode, _ face: Face, renderer: SCNSceneRenderer) {
        let screen = screen
        guard let device = renderer.device, screen.width > 0, screen.height > 0 else { return }
        let wanted = locked { self.wanted }

        for old in shown where !wanted.contains(where: { $0 === old.filter }) { old.props.removeFromParentNode() }
        shown.removeAll { old in !wanted.contains { $0 === old.filter } }
        for filter in wanted where !shown.contains(where: { $0.filter === filter }) {
            let props = filter.makeNode(device: device)
            node.addChildNode(props)
            shown.append((filter, props))
        }

        let hold = holdsBends
        var bends: [Bend] = []
        for (filter, props) in shown {
            props.isHidden = !face.isTracked
            props.enumerateHierarchy { child, _ in (child as? FaceMeshNode)?.update(from: face) }
            filter.update(node: props, face: face)
            if !hold, let more = filter.bend(face: face, node: props, renderer: renderer, screen: screen), face.isTracked { bends.append(more) }
        }
        if !hold { set(bends, on: renderer) }
    }

    private func set(_ bends: [Bend], on renderer: SCNSceneRenderer) {
        let screen = screen
        guard screen.height > 0 else { return }
        let aspect = Float(screen.width / screen.height)
        if let renderer = renderer as? SCNTechniqueSupport { ScreenBend.set(bends, aspect: aspect, on: renderer) }
        recorder?.use(bends, aspect: aspect)
    }

    // MARK: From ARKit

    func renderer(_ renderer: SCNSceneRenderer, nodeFor anchor: ARAnchor) -> SCNNode? {
        guard anchor is ARFaceAnchor else { return nil }
        shown = []
        return SCNNode()
    }

    func renderer(_ renderer: SCNSceneRenderer, didUpdate node: SCNNode, for anchor: ARAnchor) {
        guard let anchor = anchor as? ARFaceAnchor else { return }
        var face = Face(anchor)
        colors.look(at: face, in: (renderer as? ARSCNView)?.session.currentFrame)
        face.skin = colors.skin
        face.hair = colors.hair
        dress(node, face, renderer: renderer)
    }

    func renderer(_ renderer: SCNSceneRenderer, didRemove node: SCNNode, for anchor: ARAnchor) {
        if anchor is ARFaceAnchor { set([], on: renderer) }
    }

    private let backdrop = CameraBackdrop()

    /// Hands the camera picture to the screen pass, just before each frame is drawn.
    func renderer(_ renderer: SCNSceneRenderer, willRenderScene scene: SCNScene, atTime time: TimeInterval) {
        guard let view = renderer as? ARSCNView, let frame = view.session.currentFrame, let device = renderer.device else { return }
        if !saidLive {
            saidLive = true
            onCameraLive?()
        }
        let picture = backdrop.picture(of: frame, screen: screen, device: device)
        ScreenBend.set(picture, linear: ScreenBend.isLinear(renderer.colorPixelFormat), on: view)
        recorder?.use(picture)
    }

    func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
        recorder?.add(from: renderer, at: time)
    }

    func session(_ session: ARSession, didOutputAudioSampleBuffer sample: CMSampleBuffer) {
        recorder?.hear(sample)
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        if let arError = error as? ARError, arError.code == .cameraUnauthorized {
            onProblem?("Blarf needs the camera. Turn it on in Settings › Blarf.")
        } else {
            onProblem?("The camera stopped: \(error.localizedDescription)")
        }
    }

    // MARK: From a photo

    #if DEBUG
    private var standIn: (face: Face, node: SCNNode)?
    private var backgroundSize = CGSize.zero

    /// A plain view of the stand-in's photo, with its face dressed the same way.
    @MainActor func pretend(_ standIn: StandIn) -> SCNView {
        let view = SCNView(frame: .zero)
        let scene = SCNScene()
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = StandIn.fieldOfView
        camera.camera?.projectionDirection = .vertical
        camera.camera?.zNear = 0.01
        scene.rootNode.addChildNode(camera)
        let face = SCNNode()
        face.simdTransform = standIn.face.transform
        scene.rootNode.addChildNode(face)
        view.scene = scene
        view.pointOfView = camera
        view.delegate = self
        view.isPlaying = true
        view.rendersContinuously = true
        self.standIn = (standIn.face, face)
        return view
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        guard let standIn else { return }
        let screen = screen
        if backgroundSize != screen, screen.width > 0, let photo = StandIn.wanted {
            backgroundSize = screen
            renderer.scene?.background.contents = photo.background(for: screen)
        }
        dress(standIn.node, standIn.face, renderer: renderer)
    }
    #endif
}

/// Holds the camera picture and says when its size changes: the filters need it to find the face
/// on screen.
final class CameraHolder: UIView {
    private var onResize: ((CGSize) -> Void)?

    func hold(_ picture: UIView, onResize: @escaping (CGSize) -> Void) {
        self.onResize = onResize
        picture.frame = bounds
        picture.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(picture)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        onResize?(bounds.size)
    }
}

/// The camera view, for SwiftUI.
struct CameraView: UIViewRepresentable {
    let camera: FaceCamera

    func makeUIView(context: Context) -> CameraHolder { camera.view }
    func updateUIView(_ uiView: CameraHolder, context: Context) {}
}
