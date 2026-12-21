import SceneKit
import UIKit

/// How a filter bends the finished picture.
enum Bend {
    /// Round spots bulged out or pinched in: x and y on screen (0...1 from the top-left), radius in
    /// screen heights, and strength (above 0 bulges, below 0 pinches). Up to four.
    case spots([SCNVector4])
    /// Finger smears, oldest first; see SquishyFilter. Up to twelve.
    case smears([(at: SCNVector4, move: SCNVector4)])
}

/// The screen passes that do the bending (Warp.metal), as a SceneKit technique: first every
/// funhouse spot from every filter that's on, then the finger smears.
///
/// A view or renderer draws with its own copy of the technique it's given, so the numbers have to be
/// set on that copy, every frame.
enum ScreenBend {
    static let spotSlots = 16
    static let smearSlots = 12

    static func makeTechnique() -> SCNTechnique? {
        var warpInputs: [String: String] = ["colorSampler": "COLOR", "aspect": "aspect"]
        var squishInputs: [String: String] = ["colorSampler": "bent", "aspect": "aspect"]
        var symbols: [String: Any] = ["aspect": ["type": "float"], "cameraPlace": ["type": "vec4"], "cameraShift": ["type": "vec4"],
                                      "cameraY": ["type": "sampler2D"], "cameraCbCr": ["type": "sampler2D"]]
        for name in ["cameraPlace", "cameraShift", "cameraY", "cameraCbCr"] { warpInputs[name] = name }
        for slot in 0..<spotSlots {
            warpInputs["spot\(slot)"] = "spot\(slot)"
            symbols["spot\(slot)"] = ["type": "vec4"]
        }
        for slot in 0..<smearSlots {
            for name in ["at\(slot)", "move\(slot)"] {
                squishInputs[name] = name
                symbols[name] = ["type": "vec4"]
            }
        }
        let technique = SCNTechnique(dictionary: [
            "passes": [
                "blarf_warp": [
                    "draw": "DRAW_QUAD",
                    "metalVertexShader": "blarf_warp_vertex", "metalFragmentShader": "blarf_warp_fragment",
                    "inputs": warpInputs, "outputs": ["color": "bent"],
                ],
                "blarf_squish": [
                    "draw": "DRAW_QUAD",
                    "metalVertexShader": "blarf_warp_vertex", "metalFragmentShader": "blarf_squish_fragment",
                    "inputs": squishInputs, "outputs": ["color": "COLOR"],
                ],
            ],
            "targets": ["bent": ["type": "color"]],
            "sequence": ["blarf_warp", "blarf_squish"],
            "symbols": symbols,
        ])
        // Something to read until there's a camera picture.
        for name in ["cameraY", "cameraCbCr"] { technique?.setValue(SCNMaterialProperty(contents: UIColor.black), forKey: name) }
        return technique
    }

    /// Bends what `renderer` draws, if it has the technique on. `aspect` is the screen's width over
    /// its height.
    static func set(_ bends: [Bend], aspect: Float, on renderer: SCNTechniqueSupport) {
        guard let technique = renderer.technique else { return }
        func put(_ value: SCNVector4, _ name: String) {
            technique.setValue(NSValue(scnVector4: value), forKey: name)
        }
        var spots: [SCNVector4] = []
        var smears: [(at: SCNVector4, move: SCNVector4)] = []
        for bend in bends {
            switch bend {
            case .spots(let more): spots += more
            case .smears(let more): smears += more
            }
        }
        for slot in 0..<spotSlots {
            put(slot < spots.count ? spots[slot] : SCNVector4Zero, "spot\(slot)")
        }
        for slot in 0..<smearSlots {
            put(slot < smears.count ? smears[slot].at : SCNVector4Zero, "at\(slot)")
            put(slot < smears.count ? smears[slot].move : SCNVector4Zero, "move\(slot)")
        }
        technique.setValue(NSNumber(value: aspect), forKey: "aspect")
    }

    /// Paints `picture` under what `renderer` draws, or stops painting it when nil. `linear` says
    /// the renderer draws in linear colour (an sRGB pixel format), so the camera's colours are
    /// converted to match.
    static func set(_ picture: CameraBackdrop.Picture?, linear: Bool, on renderer: SCNTechniqueSupport) {
        guard let technique = renderer.technique else { return }
        guard let picture else {
            technique.setValue(NSValue(scnVector4: SCNVector4Zero), forKey: "cameraShift")
            return
        }
        let t = picture.place
        technique.setValue(SCNMaterialProperty(contents: picture.luma), forKey: "cameraY")
        technique.setValue(SCNMaterialProperty(contents: picture.chroma), forKey: "cameraCbCr")
        technique.setValue(NSValue(scnVector4: SCNVector4(Float(t.a), Float(t.b), Float(t.c), Float(t.d))), forKey: "cameraPlace")
        technique.setValue(NSValue(scnVector4: SCNVector4(Float(t.tx), Float(t.ty), 1, linear ? 1 : 0)), forKey: "cameraShift")
    }

    /// Whether a renderer drawing in `format` works in linear colour.
    static func isLinear(_ format: MTLPixelFormat) -> Bool {
        [.bgra8Unorm_srgb, .rgba8Unorm_srgb, .bgr10_xr_srgb, .bgra10_xr_srgb].contains(format)
    }
}
