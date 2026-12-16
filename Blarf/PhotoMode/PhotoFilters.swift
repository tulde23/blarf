import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// A filter for a photo you already have. It's either a funhouse warp (bulges and pinches, from
/// Core Image) or flat props drawn on every face. Props are drawn in face units (see PhotoFace):
/// eyes at (-0.5, 0) and (0.5, 0), nose near (0, 0.7), mouth near (0, 1.2).
struct PhotoFilter: Identifiable {
    let id: String
    let name: String
    let icon: String
    let look: Look

    enum Look {
        case none
        case warp((PhotoFace) -> [Bump])
        case props((PhotoFace) -> Void)
    }

    /// A round bulge (strength above 0) or pinch (below 0), in face units.
    struct Bump {
        var at: CGPoint
        var radius: CGFloat
        var strength: CGFloat
    }

    var isWarp: Bool { if case .warp = look { true } else { false } }

    var choice: FilterChoice { FilterChoice(id: id, name: name, icon: icon) }
}

enum PhotoRender {
    private static let context = CIContext()

    /// The photo with these filters on every face, each warp with its slider (see Strength).
    static func apply(_ filters: [(filter: PhotoFilter, amount: Double)], to image: CGImage, faces: [PhotoFace]) -> UIImage {
        // Faces are bent first, so props go on top of the bent face with their own shapes whole.
        let height = CGFloat(image.height)
        var picture = CIImage(cgImage: image)
        let extent = picture.extent
        var bent = false
        for (filter, amount) in filters {
            guard case .warp(let bumps) = filter.look else { continue }
            for face in faces {
                for bump in bumps(face) {
                    let at = face.image(bump.at)
                    let (radius, strength) = Strength.tune(radius: bump.radius, strength: bump.strength, amount: amount)
                    let warp = CIFilter.bumpDistortion()
                    warp.inputImage = picture.clampedToExtent()
                    warp.center = CGPoint(x: at.x, y: height - at.y)  // Core Image's origin is bottom-left
                    warp.radius = Float(radius * face.scale)
                    warp.scale = Float(strength)
                    picture = warp.outputImage?.cropped(to: extent) ?? picture
                    bent = true
                }
            }
        }
        let base = UIImage(cgImage: bent ? context.createCGImage(picture, from: extent) ?? image : image)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: extent.size, format: format).image { ctx in
            base.draw(in: CGRect(origin: .zero, size: extent.size))
            for (filter, _) in filters {
                guard case .props(let draw) = filter.look else { continue }
                for face in faces {
                    ctx.cgContext.saveGState()
                    ctx.cgContext.concatenate(face.transform)
                    draw(face)
                    ctx.cgContext.restoreGState()
                }
            }
        }
    }
}

// MARK: - The filters

enum PhotoCatalog {
    static let all: [PhotoFilter] = [
        PhotoFilter(id: "plain", name: "Plain", icon: "🙂", look: .none),
        PhotoFilter(id: "blarf", name: "Blarf", icon: "🌈", look: .props(Props.blarf)),
        PhotoFilter(id: "dog", name: "Pup", icon: "🐶", look: .props(Props.pup)),
        PhotoFilter(id: "bunny", name: "Bunny", icon: "🐰", look: .props(Props.bunny)),
        PhotoFilter(id: "kitty", name: "Kitty", icon: "🐱", look: .props(Props.kitty)),
        PhotoFilter(id: "piggy", name: "Piggy", icon: "🐷", look: .props(Props.piggy)),
        PhotoFilter(id: "bignose", name: "Big Nose", icon: "👃", look: .warp { f in
            [.init(at: f.nose, radius: 1.0, strength: 0.95),
             .init(at: f.leftEye, radius: 0.45, strength: -0.9),
             .init(at: f.rightEye, radius: 0.45, strength: -0.9)]
        }),
        PhotoFilter(id: "bigeyes", name: "Big Eyes", icon: "🥺", look: .warp { f in
            [.init(at: f.leftEye, radius: 0.6, strength: 0.9),
             .init(at: f.rightEye, radius: 0.6, strength: 0.9),
             .init(at: f.mouth, radius: 0.65, strength: -0.85)]
        }),
        PhotoFilter(id: "bigears", name: "Big Ears", icon: "👂", look: .warp { f in
            [CGFloat(-1), 1].map { side in
                // An ear the head has turned away isn't there to grow.
                let seen = max(0, min(1, 1.4 - side * f.nose.x * 4))
                return .init(at: CGPoint(x: side * (f.halfWidth + 0.15), y: 0.35), radius: 0.75, strength: 0.75 * seen)
            }
        }),
        PhotoFilter(id: "pinchy", name: "Pinchy", icon: "🤏", look: .warp { f in
            [.init(at: CGPoint(x: 0, y: 0.6), radius: 2.1, strength: -0.75)]
        }),
        PhotoFilter(id: "bighead", name: "Big Head", icon: "🤯", look: .warp { f in
            [.init(at: CGPoint(x: 0, y: 0.3), radius: 2.3, strength: 0.7)]
        }),
        PhotoFilter(id: "bigmouth", name: "Big Mouth", icon: "👄", look: .warp { f in
            [.init(at: f.mouth, radius: 0.95, strength: 0.95)]
        }),
        PhotoFilter(id: "clown", name: "Clown", icon: "🤡", look: .props(Props.clown)),
        PhotoFilter(id: "hearts", name: "Hearts", icon: "😍", look: .props(Props.hearts)),
        PhotoFilter(id: "cool", name: "Cool", icon: "😎", look: .props(Props.cool)),
        PhotoFilter(id: "royal", name: "Royal", icon: "👑", look: .props(Props.royal)),
        PhotoFilter(id: "party", name: "Party", icon: "🥳", look: .props(Props.party)),
        PhotoFilter(id: "devil", name: "Devil", icon: "😈", look: .props(Props.devil)),
        PhotoFilter(id: "angel", name: "Angel", icon: "😇", look: .props(Props.angel)),
        PhotoFilter(id: "unicorn", name: "Unicorn", icon: "🦄", look: .props(Props.unicorn)),
        PhotoFilter(id: "alien", name: "Alien", icon: "👽", look: .props(Props.alien)),
        PhotoFilter(id: "hero", name: "Hero", icon: "🦸", look: .props(Props.hero)),
        PhotoFilter(id: "love", name: "Love", icon: "💕", look: .props(Props.love)),
    ]

    static let choices = all.map(\.choice)

    static func filter(id: String) -> PhotoFilter {
        all.first { $0.id == id } ?? all[0]
    }
}

/// Flat props, drawn in face units into the current UIKit context.
private enum Props {
    static let ink = UIColor(red: 0.165, green: 0.094, blue: 0.275, alpha: 1)
    static let line: CGFloat = 0.06
    static let rainbow: [UIColor] = [0xFF4D6D, 0xFF8C42, 0xFFD23F, 0x3CCF91, 0x4D9FFF, 0x9B5DE5].map(color)

    static func color(_ hex: Int) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    // Drawing helpers.

    static func fill(_ path: UIBezierPath, _ fill: UIColor, outline: Bool = true) {
        fill.setFill()
        path.fill()
        if outline {
            ink.setStroke()
            path.lineWidth = line
            path.lineJoinStyle = .round
            path.stroke()
        }
    }

    static func oval(_ center: CGPoint, _ w: CGFloat, _ h: CGFloat, turn: CGFloat = 0) -> UIBezierPath {
        let path = UIBezierPath(ovalIn: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        path.apply(CGAffineTransform(rotationAngle: turn))
        path.apply(CGAffineTransform(translationX: center.x, y: center.y))
        return path
    }

    static func polygon(_ points: [CGPoint]) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: points[0])
        points.dropFirst().forEach { path.addLine(to: $0) }
        path.close()
        return path
    }

    static func stroke(_ path: UIBezierPath, _ color: UIColor, width: CGFloat) {
        color.setStroke()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    static func heart(_ c: CGPoint, _ size: CGFloat) -> UIBezierPath {
        let s = size / 2
        let path = UIBezierPath()
        path.move(to: CGPoint(x: c.x, y: c.y + s * 0.95))
        path.addCurve(to: CGPoint(x: c.x, y: c.y - s * 0.45),
                      controlPoint1: CGPoint(x: c.x - s * 1.5, y: c.y - s * 0.05),
                      controlPoint2: CGPoint(x: c.x - s * 0.7, y: c.y - s * 1.3))
        path.addCurve(to: CGPoint(x: c.x, y: c.y + s * 0.95),
                      controlPoint1: CGPoint(x: c.x + s * 0.7, y: c.y - s * 1.3),
                      controlPoint2: CGPoint(x: c.x + s * 1.5, y: c.y - s * 0.05))
        path.close()
        return path
    }

    static func star(_ c: CGPoint, _ r: CGFloat) -> UIBezierPath {
        polygon((0..<10).map { i in
            let a = CGFloat(i) * .pi / 5 - .pi / 2
            let len = i % 2 == 0 ? r : r * 0.45
            return CGPoint(x: c.x + cos(a) * len, y: c.y + sin(a) * len)
        })
    }

    static func whiskers(from nose: CGPoint) {
        for side: CGFloat in [-1, 1] {
            for row in 0..<3 {
                let y = nose.y + 0.12 + CGFloat(row) * 0.1
                let path = UIBezierPath()
                path.move(to: CGPoint(x: nose.x + side * 0.3, y: y))
                path.addLine(to: CGPoint(x: nose.x + side * 1.0, y: y + CGFloat(row - 1) * 0.12))
                stroke(path, ink, width: 0.035)
            }
        }
    }

    // The props.

    static func blarf(_ f: PhotoFace) {
        if f.mouthOpen < 0.3 {
            fill(oval(f.mouth, f.mouthWidth * 0.55, 0.5), color(0x5A1F2E))
        }
        for (i, c) in rainbow.enumerated() {
            let i = CGFloat(i)
            let path = UIBezierPath()
            path.move(to: CGPoint(x: f.mouth.x + 0.05, y: f.mouth.y - 0.15 + i * 0.075))
            path.addCurve(to: CGPoint(x: 2.7 - i * 0.12, y: f.mouth.y + 3.4),
                          controlPoint1: CGPoint(x: 1.4, y: f.mouth.y - 0.3 + i * 0.07),
                          controlPoint2: CGPoint(x: 2.4 - i * 0.1, y: f.mouth.y + 1.0))
            stroke(path, c, width: 0.09)
        }
        fill(star(CGPoint(x: 1.6, y: f.mouth.y - 0.5), 0.14), .white, outline: false)
        fill(star(CGPoint(x: 2.6, y: f.mouth.y + 0.6), 0.1), .white, outline: false)
    }

    static func pup(_ f: PhotoFace) {
        for side: CGFloat in [-1, 1] {
            let at = CGPoint(x: side * (f.halfWidth + 0.05), y: f.headTop * 0.42)
            fill(oval(at, 0.75, 1.55, turn: side * 0.35), color(0x8C5A33))
            fill(oval(CGPoint(x: at.x - side * 0.03, y: at.y + 0.05), 0.38, 1.05, turn: side * 0.35), color(0xFFA3B8), outline: false)
        }
        if f.mouthOpen > 0.15 {
            let tongue = oval(CGPoint(x: f.mouth.x, y: f.mouth.y + 0.35), 0.38, 0.62)
            fill(tongue, color(0xFF5C86))
            let crease = UIBezierPath()
            crease.move(to: CGPoint(x: f.mouth.x, y: f.mouth.y + 0.15))
            crease.addLine(to: CGPoint(x: f.mouth.x, y: f.mouth.y + 0.5))
            stroke(crease, color(0xD63C66), width: 0.035)
        }
        fill(oval(f.nose, 0.55, 0.38), color(0x1A1A1A))
        fill(oval(CGPoint(x: f.nose.x - 0.1, y: f.nose.y - 0.07), 0.16, 0.08), UIColor(white: 1, alpha: 0.6), outline: false)
    }

    static func bunny(_ f: PhotoFace) {
        for side: CGFloat in [-1, 1] {
            let at = CGPoint(x: side * 0.45, y: f.headTop - 0.65)
            fill(oval(at, 0.55, 1.9, turn: side * 0.15), .white)
            fill(oval(CGPoint(x: at.x, y: at.y + 0.05), 0.28, 1.4, turn: side * 0.15), color(0xFFB3C7), outline: false)
        }
        whiskers(from: f.nose)
        fill(oval(f.nose, 0.24, 0.16), color(0xFF7EB6))
        for side: CGFloat in [-1, 1] {
            let tooth = UIBezierPath(roundedRect: CGRect(x: f.mouth.x + (side < 0 ? -0.17 : 0.01), y: f.mouth.y - 0.04,
                                                         width: 0.16, height: 0.26), cornerRadius: 0.04)
            fill(tooth, .white)
        }
    }

    static func kitty(_ f: PhotoFace) {
        for side: CGFloat in [-1, 1] {
            let base = f.headTop + 0.2
            fill(polygon([CGPoint(x: side * 0.35, y: base), CGPoint(x: side * 1.15, y: base + 0.15),
                          CGPoint(x: side * 0.95, y: base - 0.85)]), color(0xFF9F43))
            fill(polygon([CGPoint(x: side * 0.52, y: base), CGPoint(x: side * 0.98, y: base + 0.08),
                          CGPoint(x: side * 0.88, y: base - 0.5)]), color(0xFFB3C7), outline: false)
        }
        whiskers(from: f.nose)
        fill(polygon([CGPoint(x: f.nose.x - 0.14, y: f.nose.y - 0.06), CGPoint(x: f.nose.x + 0.14, y: f.nose.y - 0.06),
                      CGPoint(x: f.nose.x, y: f.nose.y + 0.1)]), color(0xFF7EB6))
    }

    static func piggy(_ f: PhotoFace) {
        for side: CGFloat in [-1, 1] {
            let base = f.headTop + 0.35
            fill(polygon([CGPoint(x: side * 0.55, y: base), CGPoint(x: side * 1.15, y: base + 0.2),
                          CGPoint(x: side * 1.15, y: base - 0.55)]), color(0xFF9FBF))
        }
        let snout = CGPoint(x: f.nose.x, y: f.nose.y + 0.02)
        fill(oval(snout, 0.75, 0.55), color(0xFF9FBF))
        for side: CGFloat in [-1, 1] {
            fill(oval(CGPoint(x: snout.x + side * 0.15, y: snout.y), 0.13, 0.22), color(0x8A2F4F), outline: false)
        }
    }

    static func clown(_ f: PhotoFace) {
        for side: CGFloat in [-1, 1] {
            // A curly puff over each ear.
            let curls: [(CGFloat, CGFloat)] = [(0.05, -0.45), (0.5, -0.15), (0.0, 0.05), (0.55, 0.35), (0.15, 0.5)]
            for (k, (dx, dy)) in curls.enumerated() {
                let at = CGPoint(x: side * (f.halfWidth + 0.05 + dx), y: f.headTop * 0.42 + dy)
                fill(oval(at, 0.62, 0.62), rainbow[k % rainbow.count])
            }
        }
        fill(oval(f.nose, 0.6, 0.6), color(0xE8202A))
        fill(oval(CGPoint(x: f.nose.x - 0.12, y: f.nose.y - 0.13), 0.16, 0.1), UIColor(white: 1, alpha: 0.7), outline: false)
    }

    static func hearts(_ f: PhotoFace) {
        for side: CGFloat in [-1, 1] {
            let arm = UIBezierPath()
            arm.move(to: CGPoint(x: side * 0.85, y: -0.05))
            arm.addLine(to: CGPoint(x: side * (f.halfWidth + 0.1), y: -0.15))
            stroke(arm, ink, width: 0.07)
        }
        let bridge = UIBezierPath()
        bridge.move(to: CGPoint(x: -0.2, y: -0.05))
        bridge.addQuadCurve(to: CGPoint(x: 0.2, y: -0.05), controlPoint: CGPoint(x: 0, y: -0.2))
        stroke(bridge, ink, width: 0.07)
        for eye in [f.leftEye, f.rightEye] {
            fill(heart(CGPoint(x: eye.x, y: eye.y + 0.05), 0.85), color(0xFF4D8D).withAlphaComponent(0.93))
            fill(oval(CGPoint(x: eye.x - 0.15, y: eye.y - 0.1), 0.15, 0.08, turn: -0.5), UIColor(white: 1, alpha: 0.6), outline: false)
        }
    }

    static func cool(_ f: PhotoFace) {
        let rows = [
            "XXXXXXXXXXXXXXXXXXXXXXXXXX",
            "..XWWXXXXXX..XWWXXXXXX....",
            "..XXWWXXXXX..XXWWXXXXX....",
            "..XXXXXXXXX..XXXXXXXXX....",
            "...XXXXXXX....XXXXXXX.....",
        ]
        let cell: CGFloat = 0.1
        let left: CGFloat = -1.1, top: CGFloat = -0.22
        for (r, row) in rows.enumerated() {
            for (c, ch) in row.enumerated() where ch != "." {
                (ch == "W" ? UIColor.white : UIColor.black).setFill()
                UIBezierPath(rect: CGRect(x: left + CGFloat(c) * cell, y: top + CGFloat(r) * cell,
                                          width: cell + 0.002, height: cell + 0.002)).fill()
            }
        }
    }

    static func royal(_ f: PhotoFace) {
        let base = f.headTop + 0.35, h: CGFloat = 0.8, w: CGFloat = 1.7
        var points = [CGPoint(x: -w / 2, y: base)]
        for k in 0...4 {
            let x = -w / 2 + CGFloat(k) * w / 4
            points.append(CGPoint(x: x, y: base - h))
            if k < 4 { points.append(CGPoint(x: x + w / 8, y: base - h * 0.45)) }
        }
        points.append(CGPoint(x: w / 2, y: base))
        fill(polygon(points), color(0xFFCF33))
        for (k, c) in [0xFF4D6D, 0x4D9FFF, 0x3CCF91].enumerated() {
            fill(oval(CGPoint(x: CGFloat(k - 1) * 0.5, y: base - 0.2), 0.18, 0.18), color(c))
        }
        for k in 0...4 {
            fill(oval(CGPoint(x: -w / 2 + CGFloat(k) * w / 4, y: base - h), 0.14, 0.14), .white)
        }
    }

    static func party(_ f: PhotoFace) {
        let base = CGPoint(x: 0.3, y: f.headTop + 0.35)
        let ctx = UIGraphicsGetCurrentContext()
        ctx?.saveGState()
        ctx?.translateBy(x: base.x, y: base.y)
        ctx?.rotate(by: 0.3)
        let cone = polygon([CGPoint(x: -0.6, y: 0), CGPoint(x: 0.6, y: 0), CGPoint(x: 0, y: -1.7)])
        fill(cone, color(0xFF7EB6), outline: false)
        ctx?.saveGState()
        cone.addClip()
        for k in 0..<4 {
            let band = UIBezierPath()
            band.move(to: CGPoint(x: -1, y: -0.2 - CGFloat(k) * 0.42))
            band.addLine(to: CGPoint(x: 1, y: 0.1 - CGFloat(k) * 0.42))
            stroke(band, color(0xFFD23F), width: 0.14)
        }
        ctx?.restoreGState()
        ink.setStroke(); cone.lineWidth = line; cone.stroke()
        fill(oval(CGPoint(x: 0, y: -1.75), 0.35, 0.35), color(0x4D9FFF))
        ctx?.restoreGState()
        for (k, at) in [(-1.6, -0.6), (1.7, -0.2), (-1.4, 0.9), (1.6, 1.2), (-0.9, -2.2), (1.3, -1.9)].enumerated() {
            let piece = UIBezierPath(rect: CGRect(x: -0.07, y: -0.04, width: 0.14, height: 0.08))
            piece.apply(CGAffineTransform(rotationAngle: CGFloat(k) * 0.7))
            piece.apply(CGAffineTransform(translationX: at.0, y: at.1))
            fill(piece, rainbow[k % rainbow.count], outline: false)
        }
    }

    static func devil(_ f: PhotoFace) {
        for side: CGFloat in [-1, 1] {
            let base = f.headTop + 0.4
            let horn = UIBezierPath()
            horn.move(to: CGPoint(x: side * 0.35, y: base))
            horn.addQuadCurve(to: CGPoint(x: side * 0.95, y: base - 0.85), controlPoint: CGPoint(x: side * 0.35, y: base - 0.55))
            horn.addQuadCurve(to: CGPoint(x: side * 0.8, y: base), controlPoint: CGPoint(x: side * 0.8, y: base - 0.4))
            horn.close()
            fill(horn, color(0xE0262B))
        }
    }

    static func angel(_ f: PhotoFace) {
        let at = CGPoint(x: 0, y: f.headTop - 0.3)
        stroke(oval(at, 1.6, 0.42), color(0xFFE680).withAlphaComponent(0.45), width: 0.3)
        stroke(oval(at, 1.6, 0.42), color(0xFFCF33), width: 0.13)
    }

    static func unicorn(_ f: PhotoFace) {
        let base = f.headTop + 0.4
        let horn = polygon([CGPoint(x: -0.27, y: base), CGPoint(x: 0.27, y: base), CGPoint(x: 0, y: base - 1.45)])
        fill(horn, color(0xFFF3C4), outline: false)
        UIGraphicsGetCurrentContext()?.saveGState()
        horn.addClip()
        for k in 0..<5 {
            let band = UIBezierPath()
            band.move(to: CGPoint(x: -0.4, y: base - 0.05 - CGFloat(k) * 0.3))
            band.addLine(to: CGPoint(x: 0.4, y: base - 0.25 - CGFloat(k) * 0.3))
            stroke(band, color(0xF2B53A), width: 0.06)
        }
        UIGraphicsGetCurrentContext()?.restoreGState()
        ink.setStroke(); horn.lineWidth = line; horn.stroke()
        for side: CGFloat in [-1, 1] {
            fill(oval(CGPoint(x: side * 0.72, y: f.nose.y + 0.05), 0.42, 0.22), color(0xFF7EB6).withAlphaComponent(0.45), outline: false)
        }
        fill(star(CGPoint(x: -1.2, y: f.headTop + 0.1), 0.15), color(0xFFD23F))
        fill(star(CGPoint(x: 1.25, y: f.headTop - 0.2), 0.12), color(0xFF7EB6))
    }

    static func alien(_ f: PhotoFace) {
        for side: CGFloat in [-1, 1] {
            let base = CGPoint(x: side * 0.35, y: f.headTop + 0.35)
            let tip = CGPoint(x: side * 0.75, y: f.headTop - 1.0)
            let stalk = UIBezierPath()
            stalk.move(to: base)
            stalk.addCurve(to: tip, controlPoint1: CGPoint(x: side * 0.1, y: base.y - 0.6),
                           controlPoint2: CGPoint(x: side * 0.9, y: base.y - 0.7))
            stroke(stalk, ink, width: 0.07)
            fill(oval(tip, 0.38, 0.38), color(0xC6FF4D))
        }
    }

    static func hero(_ f: PhotoFace) {
        let mask = UIBezierPath(roundedRect: CGRect(x: -(f.halfWidth - 0.05), y: -0.32, width: 2 * (f.halfWidth - 0.05), height: 0.62),
                                cornerRadius: 0.3)
        mask.append(oval(f.leftEye, 0.42, 0.28))
        mask.append(oval(f.rightEye, 0.42, 0.28))
        mask.usesEvenOddFillRule = true
        fill(mask, color(0xD91A26))
        fill(polygon([CGPoint(x: 0.08, y: -1.15), CGPoint(x: -0.18, y: -0.72), CGPoint(x: 0, y: -0.72),
                      CGPoint(x: -0.08, y: -0.42), CGPoint(x: 0.2, y: -0.85), CGPoint(x: 0.02, y: -0.85)]), color(0xFFD23F))
    }

    static func love(_ f: PhotoFace) {
        for side: CGFloat in [-1, 1] {
            fill(heart(CGPoint(x: side * 0.75, y: f.nose.y + 0.05), 0.45), color(0xFF5C9D))
        }
        for (at, size) in [(CGPoint(x: -1.5, y: -1.2), 0.5), (CGPoint(x: 1.6, y: -0.6), 0.4),
                           (CGPoint(x: 1.3, y: -1.9), 0.3), (CGPoint(x: -1.7, y: 0.2), 0.3)] {
            fill(heart(at, size), color(0xFF7EB6))
        }
    }
}
