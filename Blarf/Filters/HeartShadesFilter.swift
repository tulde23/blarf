import ARKit
import SceneKit

/// Heart-shaped pink sunglasses.
final class HeartShadesFilter: FaceFilter {
    init() { super.init(id: "hearts", name: "Hearts", icon: "😍") }

    override func makeNode(device: MTLDevice) -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Parts.occluder(device: device))

        let frame = Parts.material(UIColor(red: 1.0, green: 0.2, blue: 0.6, alpha: 1), shiny: true)
        let lens = Parts.material(UIColor(red: 0.9, green: 0.1, blue: 0.45, alpha: 1), shiny: true)
        lens.transparency = 0.8

        // The heart is drawn 100 units wide and scaled down, so SceneKit keeps its curves smooth.
        let scale: Float = 0.00045
        for side: Float in [-1, 1] {
            let shape = SCNShape(path: Self.heart(), extrusionDepth: 4)
            let heart = Parts.node(shape, lens, at: SCNVector3(side * 0.031, FaceSpot.eyeLine, 0.062))
            heart.scale = SCNVector3(scale, scale, scale)
            root.addChildNode(heart)

            let arm = Parts.node(SCNBox(width: 0.003, height: 0.004, length: 0.09, chamferRadius: 0),
                                 frame, at: SCNVector3(side * 0.07, FaceSpot.eyeLine + 0.006, 0.018))
            root.addChildNode(arm)
        }
        root.addChildNode(Parts.node(SCNBox(width: 0.018, height: 0.004, length: 0.003, chamferRadius: 0),
                                     frame, at: SCNVector3(0, FaceSpot.eyeLine + 0.006, 0.063)))
        return root
    }

    /// A heart about 100 wide, point down, centered on the origin.
    private static func heart() -> UIBezierPath {
        let p = UIBezierPath()
        p.move(to: CGPoint(x: 0, y: -45))
        p.addCurve(to: CGPoint(x: -50, y: 15),
                   controlPoint1: CGPoint(x: -20, y: -25), controlPoint2: CGPoint(x: -50, y: -10))
        p.addArc(withCenter: CGPoint(x: -25, y: 15), radius: 25, startAngle: .pi, endAngle: 0, clockwise: false)
        p.addArc(withCenter: CGPoint(x: 25, y: 15), radius: 25, startAngle: .pi, endAngle: 0, clockwise: false)
        p.addCurve(to: CGPoint(x: 0, y: -45),
                   controlPoint1: CGPoint(x: 50, y: -10), controlPoint2: CGPoint(x: 20, y: -25))
        p.close()
        return p
    }
}
