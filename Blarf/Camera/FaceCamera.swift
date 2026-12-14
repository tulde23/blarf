import ARKit
import SceneKit
import SwiftUI

/// The front camera with face tracking, and the filter drawn on the face.
@MainActor
final class FaceCamera: ObservableObject {
    /// Something the person needs to fix (the camera turned off in Settings), or nil.
    @Published private(set) var problem: String?

    /// Face tracking needs the TrueDepth camera (iPhone X and later).
    let isSupported = ARFaceTrackingConfiguration.isSupported

    let sceneView = ARSCNView(frame: .zero)
    private let director = FilterDirector()

    init() {
        sceneView.delegate = director
        sceneView.automaticallyUpdatesLighting = true
        sceneView.autoenablesDefaultLighting = true
        director.onProblem = { [weak self] message in
            DispatchQueue.main.async { self?.problem = message }
        }
    }

    func start() {
        guard isSupported else { return }
        let config = ARFaceTrackingConfiguration()
        config.isLightEstimationEnabled = true
        config.maximumNumberOfTrackedFaces = 1
        problem = nil
        sceneView.session.run(config, options: [.resetTracking, .removeExistingAnchors])
    }

    func pause() {
        sceneView.session.pause()
    }

    func use(_ filter: FaceFilter) {
        director.use(filter)
    }

    /// What's on screen right now: the camera image with the filter, mirrored like a selfie.
    func snapshot() -> UIImage {
        sceneView.snapshot()
    }
}

/// Puts the chosen filter on the tracked face. Runs on SceneKit's render thread.
private final class FilterDirector: NSObject, ARSCNViewDelegate {
    var onProblem: ((String) -> Void)?

    private let lock = NSLock()
    private var wanted: FaceFilter = FilterCatalog.filter(id: FilterCatalog.startingId)

    // Touched only on the render thread.
    private var shown: FaceFilter?
    private var props: SCNNode?

    func use(_ filter: FaceFilter) {
        lock.lock()
        wanted = filter
        lock.unlock()
    }

    func renderer(_ renderer: SCNSceneRenderer, nodeFor anchor: ARAnchor) -> SCNNode? {
        guard anchor is ARFaceAnchor else { return nil }
        shown = nil
        props = nil
        return SCNNode()
    }

    func renderer(_ renderer: SCNSceneRenderer, didUpdate node: SCNNode, for anchor: ARAnchor) {
        guard let face = anchor as? ARFaceAnchor, let device = renderer.device else { return }

        lock.lock()
        let filter = wanted
        lock.unlock()

        if filter !== shown {
            props?.removeFromParentNode()
            let fresh = filter.makeNode(device: device)
            node.addChildNode(fresh)
            props = fresh
            shown = filter
        }
        guard let props = props else { return }

        props.isHidden = !face.isTracked
        props.enumerateHierarchy { child, _ in
            (child.geometry as? ARSCNFaceGeometry)?.update(from: face.geometry)
        }
        filter.update(node: props, face: face)
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        if let arError = error as? ARError, arError.code == .cameraUnauthorized {
            onProblem?("Blarf needs the camera. Turn it on in Settings › Blarf.")
        } else {
            onProblem?("The camera stopped: \(error.localizedDescription)")
        }
    }
}

/// The camera view, for SwiftUI.
struct CameraView: UIViewRepresentable {
    let camera: FaceCamera

    func makeUIView(context: Context) -> ARSCNView { camera.sceneView }
    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}
