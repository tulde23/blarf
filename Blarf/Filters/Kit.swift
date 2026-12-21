import ARKit
import SceneKit
import UIKit

// Shared pieces for building filters: hats, whiskers, emoji stickers, particles, and named
// expressions. Everything here runs on SceneKit's render thread, like the filters themselves.

extension Parts {
    static func ball(_ radius: CGFloat, _ material: SCNMaterial, at position: SCNVector3) -> SCNNode {
        node(SCNSphere(radius: radius), material, at: position)
    }

    /// A cone standing on its base at the origin, point up.
    static func cone(radius: CGFloat, height: CGFloat, _ material: SCNMaterial) -> SCNNode {
        let cone = node(SCNCone(topRadius: 0, bottomRadius: radius, height: height), material,
                        at: SCNVector3(0, Float(height) / 2, 0))
        let holder = SCNNode()
        holder.addChildNode(cone)
        return holder
    }

    /// A top hat sitting on the origin.
    static func topHat(_ color: UIColor, band: UIColor) -> SCNNode {
        let hat = SCNNode()
        let felt = material(color)
        hat.addChildNode(node(SCNCylinder(radius: 0.085, height: 0.006), felt, at: SCNVector3(0, 0, 0)))
        hat.addChildNode(node(SCNCylinder(radius: 0.055, height: 0.08), felt, at: SCNVector3(0, 0.043, 0)))
        hat.addChildNode(node(SCNCylinder(radius: 0.0555, height: 0.014), material(band), at: SCNVector3(0, 0.012, 0)))
        return hat
    }

    /// Three whiskers each side of the nose, in a node named "whiskers".
    static func whiskers(_ color: UIColor) -> SCNNode {
        let group = SCNNode()
        group.name = "whiskers"
        let m = material(color)
        for side: Float in [-1, 1] {
            for (row, tilt) in [Float(-0.18), 0, 0.18].enumerated() {
                let w = node(SCNCylinder(radius: 0.0007, height: 0.055), m,
                             at: SCNVector3(side * 0.045, -0.012 - Float(row) * 0.006, 0.062))
                w.eulerAngles.z = .pi / 2 + side * tilt
                group.addChildNode(w)
            }
        }
        return group
    }

    /// Vertical stripes, for wrapping round a cone or a cylinder.
    static func stripes(_ colors: [UIColor], count: Int = 8) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 256, height: 256)).image { ctx in
            let w = 256 / CGFloat(count)
            for i in 0..<count {
                colors[i % colors.count].setFill()
                ctx.fill(CGRect(x: CGFloat(i) * w, y: 0, width: w, height: 256))
            }
        }
    }

    /// Polka dots on a background color.
    static func dots(_ background: UIColor, dot: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 256, height: 256)).image { ctx in
            background.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 256, height: 256))
            dot.setFill()
            for row in 0..<6 {
                for col in 0..<6 {
                    let x = CGFloat(col) * 44 + (row % 2 == 0 ? 6 : 28)
                    ctx.cgContext.fillEllipse(in: CGRect(x: x, y: CGFloat(row) * 44 + 8, width: 16, height: 16))
                }
            }
        }
    }

    static func textured(_ image: UIImage) -> SCNMaterial {
        let m = material(.white)
        m.diffuse.contents = image
        return m
    }
}

/// Emoji as pictures: flat stickers on the face, or particles.
enum Emoji {
    static func image(_ text: String, size: CGFloat = 160) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { _ in
            let string = NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: size * 0.8)])
            let box = string.size()
            string.draw(at: CGPoint(x: (size - box.width) / 2, y: (size - box.height) / 2))
        }
    }

    /// A chunky outlined word ("BOO!", "POW!"), drawn in the middle of a square, so it works as a
    /// particle image as well as a sticker.
    static func word(_ text: String, fill: UIColor, outline: UIColor, size: CGFloat = 320) -> UIImage {
        func styled(_ points: CGFloat) -> NSAttributedString {
            var font = UIFont.systemFont(ofSize: points, weight: .black)
            if let rounded = font.fontDescriptor.withDesign(.rounded) { font = UIFont(descriptor: rounded, size: points) }
            return NSAttributedString(string: text, attributes: [
                .font: font, .foregroundColor: fill, .strokeColor: outline, .strokeWidth: -7,
            ])
        }
        var string = styled(size * 0.3)
        // A long word is shrunk to fit across.
        let wide = string.size().width
        if wide > size * 0.94 { string = styled(size * 0.3 * size * 0.94 / wide) }
        return UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { _ in
            let box = string.size()
            string.draw(at: CGPoint(x: (size - box.width) / 2, y: (size - box.height) / 2))
        }
    }

    /// Any square picture as a flat sticker `width` meters across, facing out of the face.
    static func sticker(image: UIImage, width: CGFloat, at position: SCNVector3) -> SCNNode {
        let plane = SCNPlane(width: width, height: width)
        let m = SCNMaterial()
        m.diffuse.contents = image
        m.lightingModel = .constant
        m.isDoubleSided = true
        plane.firstMaterial = m
        let node = SCNNode(geometry: plane)
        node.position = position
        return node
    }

    /// A flat emoji `width` meters across, facing out of the face.
    static func sticker(_ text: String, width: CGFloat, at position: SCNVector3) -> SCNNode {
        let plane = SCNPlane(width: width, height: width)
        let m = SCNMaterial()
        m.diffuse.contents = image(text)
        m.lightingModel = .constant
        m.isDoubleSided = true
        plane.firstMaterial = m
        let node = SCNNode(geometry: plane)
        node.position = position
        return node
    }
}

enum Particles {
    /// A particle system that starts switched off (birth rate 0); turn it on with
    /// `SCNNode.emit(_:)`. Drops fade in and out. `gravity` is meters/s² along world y.
    static func system(image: UIImage = Parts.dot, size: CGFloat, life: CGFloat = 1.5,
                       speed: CGFloat, direction: SCNVector3, spread: CGFloat, gravity: Float,
                       color: UIColor = .white, spin: Bool = false,
                       shape: SCNGeometry = SCNSphere(radius: 0.01)) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.birthRate = 0
        p.particleImage = image
        p.particleColor = color
        p.particleSize = size
        p.particleSizeVariation = size * 0.4
        p.particleLifeSpan = life
        p.particleLifeSpanVariation = life * 0.25
        p.particleVelocity = speed
        p.particleVelocityVariation = speed * 0.3
        p.emittingDirection = direction
        p.spreadingAngle = spread
        p.acceleration = SCNVector3(0, gravity, 0)
        p.emitterShape = shape
        p.isLightingEnabled = false
        p.blendMode = .alpha
        if spin {
            p.particleAngleVariation = 180
            p.particleAngularVelocityVariation = 360
        }
        let fade = CAKeyframeAnimation()
        let opacities: [Double] = [0, 1, 1, 0]
        fade.values = opacities as [Any]
        fade.keyTimes = [0, 0.1, 0.8, 1]
        fade.duration = 1
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        return p
    }

    /// An empty node at `position` that carries particle systems.
    static func emitter(_ name: String, at position: SCNVector3, _ systems: SCNParticleSystem...) -> SCNNode {
        let node = SCNNode()
        node.name = name
        node.position = position
        systems.forEach { node.addParticleSystem($0) }
        return node
    }
}

extension SCNNode {
    /// The first node below this one with that name.
    func child(_ name: String) -> SCNNode? { childNode(withName: name, recursively: true) }

    /// Sets how many particles a second every system on this node makes.
    func emit(_ rate: CGFloat) {
        particleSystems?.forEach { $0.birthRate = rate }
    }

    /// Spins forever about an axis, one turn every `seconds`.
    func spin(y seconds: TimeInterval) {
        runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: seconds)))
    }

    /// Bobs up and down forever.
    func bob(by distance: CGFloat, seconds: TimeInterval) {
        let up = SCNAction.moveBy(x: 0, y: distance, z: 0, duration: seconds / 2)
        up.timingMode = .easeInEaseOut
        runAction(.repeatForever(.sequence([up, up.reversed()])))
    }
}

extension Face {
    var mouthOpen: Float { amount(.jawOpen) }
    var smile: Float { (amount(.mouthSmileLeft) + amount(.mouthSmileRight)) / 2 }
    /// Both eyes shut (the less-closed eye decides).
    var eyesClosed: Float { min(amount(.eyeBlinkLeft), amount(.eyeBlinkRight)) }
    var browsUp: Float { amount(.browInnerUp) }
    var browsDown: Float { (amount(.browDownLeft) + amount(.browDownRight)) / 2 }
    var puff: Float { amount(.cheekPuff) }
    var pucker: Float { amount(.mouthPucker) }
    var sneer: Float { (amount(.noseSneerLeft) + amount(.noseSneerRight)) / 2 }
}
