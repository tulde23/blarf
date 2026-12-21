import ARKit
import SceneKit

/// One tracked face, for the filters. On a phone it's a copy of ARKit's face; in the simulator,
/// which has no face tracking, StandIn.swift makes one from a photo.
///
/// Face space is ARKit's: meters, origin in the middle of the head, +y up, +z out through the nose.
struct Face {
    var isTracked = true
    /// Face space to world space.
    var transform = matrix_identity_float4x4
    /// The face's surface, in face space, and its triangles (holes left for the eyes and mouth).
    var vertices: [SIMD3<Float>] = []
    var triangles: [Int16] = []
    /// The middles of the eyes, in face space. Left is the person's own left, at +x.
    var leftEye = SCNVector3Zero
    var rightEye = SCNVector3Zero
    /// What the eyes look at, in face space.
    var lookAtPoint = SIMD3<Float>(0, 0, 0.5)
    var expressions: [ARFaceAnchor.BlendShapeLocation: Float] = [:]
    /// The person's skin and eyebrow colors in this picture (see FaceColors).
    var skin = UIColor(red: 0.88, green: 0.7, blue: 0.59, alpha: 1)
    var hair = UIColor(red: 0.27, green: 0.18, blue: 0.13, alpha: 1)

    /// One expression, 0 (neutral) to 1 (fully), e.g. `.jawOpen`, `.browInnerUp`, `.eyeBlinkLeft`.
    func amount(_ shape: ARFaceAnchor.BlendShapeLocation) -> Float { expressions[shape] ?? 0 }

    /// The middle of an eye, in face space.
    func eye(left: Bool) -> SCNVector3 { left ? leftEye : rightEye }
}

extension Face {
    init(_ anchor: ARFaceAnchor) {
        func middle(_ t: simd_float4x4) -> SCNVector3 { SCNVector3(t.columns.3.x, t.columns.3.y, t.columns.3.z) }
        self.init(isTracked: anchor.isTracked, transform: anchor.transform,
                  vertices: anchor.geometry.vertices, triangles: anchor.geometry.triangleIndices,
                  leftEye: middle(anchor.leftEyeTransform), rightEye: middle(anchor.rightEyeTransform),
                  lookAtPoint: anchor.lookAtPoint, expressions: anchor.blendShapes.mapValues(\.floatValue))
    }
}

/// The face as a mesh that follows it: painted with a material, or an invisible hider.
///
/// The tracked face stops partway up the forehead, so a painted one carries on from its top edge,
/// over the curve of the head to the hairline.
final class FaceMeshNode: SCNNode {
    private let material: SCNMaterial
    private let forehead: Bool
    private let textured: Bool
    /// Each tracked point's place in a flat picture of the face, from the first frame: kept, so a
    /// painted picture stays on the same bit of skin as the face moves.
    private var restSpots: [CGPoint] = []
    /// How far this face's mouth is from where `spot` expects it, so painted pictures line up
    /// with the real mouth. Found once, from the mouth's hole.
    private var mouthShift = SIMD2<Float>(0, 0)
    /// The top edge, worked out once from the triangles: they never change, only the points do.
    private var edge: [Int] = []
    private var indices: [Int32] = []
    private var triangleCount = 0

    /// `textured` gives the mesh texture coordinates: see `FaceMeshNode.spot`.
    init(material: SCNMaterial, forehead: Bool, textured: Bool = false) {
        self.material = material
        self.forehead = forehead
        self.textured = textured
        super.init()
        geometry = SCNGeometry()
        geometry?.firstMaterial = material
    }

    required init?(coder: NSCoder) { fatalError("Not from a file") }

    /// The head's surface above the tracked face: up, back, and in toward the middle (a share of the
    /// width), from the edge, when the edge is at `usualTop`.
    private static let rows: [(up: Float, back: Float, inward: Float)] = [(0.013, 0.005, 0.02), (0.025, 0.013, 0.06), (0.034, 0.023, 0.12)]
    private static let usualTop: Float = 0.083
    /// Where the edge starts to climb: about eye level.
    private static let low: Float = 0.024

    func update(from face: Face) {
        guard !face.vertices.isEmpty else { return }
        if face.triangles.count != triangleCount { prepare(face) }

        var points = face.vertices
        if !edge.isEmpty {
            let top = edge.map { points[$0].y }.max() ?? Self.usualTop
            // However far up the tracker's face goes, stop at the same hairline.
            let height = max(0, min(1, 1 - (top - Self.usualTop) / 0.034))
            for row in Self.rows {
                for id in edge {
                    let p = face.vertices[id]
                    // All of it in the middle, easing to nothing at the temples.
                    let share = max(0, min(1, (p.y - Self.low) / (top - Self.low))) * height
                    points.append(p + SIMD3(-p.x * row.inward * share, row.up * share, -row.back * share))
                }
            }
        }

        var normals = [SIMD3<Float>](repeating: .zero, count: points.count)
        for k in stride(from: 0, to: indices.count, by: 3) {
            let a = Int(indices[k]), b = Int(indices[k + 1]), c = Int(indices[k + 2])
            let n = cross(points[b] - points[a], points[c] - points[a])
            normals[a] += n
            normals[b] += n
            normals[c] += n
        }

        // Painted skin at the same depth must win over the hider, so that sits a hair inside.
        if !forehead {
            for i in points.indices where simd_length_squared(normals[i]) > 0 { points[i] -= simd_normalize(normals[i]) * 0.0015 }
        }

        var sources = [
            SCNGeometrySource(vertices: points.map { SCNVector3($0) }),
            SCNGeometrySource(normals: normals.map { SCNVector3(simd_length_squared($0) > 0 ? simd_normalize($0) : SIMD3(0, 0, 1)) }),
        ]
        if textured {
            let shift = SIMD3(mouthShift.x, mouthShift.y, 0)
            if restSpots.count != face.vertices.count { restSpots = face.vertices.map { Self.spot($0 + shift) } }
            sources.append(SCNGeometrySource(textureCoordinates: restSpots + points[face.vertices.count...].map { Self.spot($0 + shift) }))
        }
        let mesh = SCNGeometry(sources: sources, elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
        mesh.firstMaterial = material
        geometry = mesh
    }

    /// Where a point of the face lands in a square picture painted on it: the face seen from the
    /// front, 0.2 m wide and 0.24 m tall, centred 1 cm above the nose. So the eyes are near
    /// (0.34, 0.43) and (0.66, 0.43), the nose tip near (0.5, 0.56) and the mouth at (0.5, 0.74):
    /// every face is moved so that its mouth lands there exactly.
    private static let mouthLevel: Float = 0.01 - 0.24 * 0.24  // where (0.5, 0.74) is

    static func spot(_ p: SIMD3<Float>) -> CGPoint {
        CGPoint(x: 0.5 + CGFloat(p.x) / 0.2, y: 0.5 - CGFloat(p.y - 0.01) / 0.24)
    }

    private func prepare(_ face: Face) {
        triangleCount = face.triangles.count
        indices = face.triangles.map(Int32.init)
        // An edge with a triangle on one side only is on the rim of the face, or of an eye or the
        // mouth. Walking them in triangle order goes round each rim.
        func key(_ a: Int32, _ b: Int32) -> Int64 { Int64(a) << 32 | Int64(b) }
        var sides = Set<Int64>()
        for k in stride(from: 0, to: indices.count, by: 3) {
            for (a, b) in [(0, 1), (1, 2), (2, 0)] { sides.insert(key(indices[k + a], indices[k + b])) }
        }
        var next: [Int32: Int32] = [:]
        for side in sides {
            let a = Int32(side >> 32), b = Int32(truncatingIfNeeded: side)
            if !sides.contains(key(b, a)) { next[a] = b }
        }
        func width(_ ids: [Int32]) -> Float {
            let xs = ids.map { face.vertices[Int($0)].x }
            return (xs.max() ?? 0) - (xs.min() ?? 0)
        }
        var loops: [[Int32]] = []
        while let start = next.keys.first {
            var loop: [Int32] = []
            var here = start
            while let after = next.removeValue(forKey: here) {
                loop.append(here)
                here = after
            }
            loops.append(loop)
        }
        guard let rim = loops.max(by: { width($0) < width($1) }) else { return }
        // The mouth's hole is the lowest of the others (the eyes are higher).
        func middle(_ ids: [Int32]) -> SIMD3<Float> { ids.reduce(SIMD3<Float>()) { $0 + face.vertices[Int($1)] } / Float(ids.count) }
        if let mouth = loops.filter({ $0 != rim && $0.count > 4 }).min(by: { middle($0).y < middle($1).y }) {
            let m = middle(mouth)
            mouthShift = SIMD2(-m.x, Self.mouthLevel - m.y)
        }
        guard forehead else {
            // The hider covers the eyes and mouth too, or props behind the head would show through.
            for loop in loops where loop != rim {
                for k in 1..<max(2, loop.count - 1) where loop.count > 2 { indices += [loop[k + 1], loop[k], loop[0]] }
            }
            return
        }

        // The part above eye level, in one piece: start the walk from somewhere below it.
        guard let below = rim.firstIndex(where: { face.vertices[Int($0)].y < Self.low }) else { return }
        let turned = rim[below...] + rim[..<below]
        edge = turned.map(Int.init).filter { face.vertices[$0].y >= Self.low }
        guard edge.count > 2 else {
            edge = []
            return
        }

        let count = face.vertices.count
        for row in Self.rows.indices {
            func id(_ r: Int, _ k: Int) -> Int32 { Int32(r < 0 ? edge[k] : count + r * edge.count + k) }
            for k in 0..<edge.count - 1 {
                let (a, b) = (id(row - 1, k), id(row - 1, k + 1))
                let (c, d) = (id(row, k), id(row, k + 1))
                indices += [b, a, c, b, c, d]
            }
        }
    }
}
