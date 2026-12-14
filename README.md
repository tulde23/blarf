# Blarf

Silly face filters for iPhone. Free, no ads, no accounts, no tracking: nothing leaves the phone.

Native Swift: SwiftUI for the screen, ARKit face tracking (TrueDepth camera, so iPhone X or
later) and SceneKit for the props. Face tracking needs a real phone; the simulator can't run it.

## Layout

| Path | What |
| --- | --- |
| `Blarf/ContentView.swift` | The screen: camera, filter carousel, shutter |
| `Blarf/PhotoPreview.swift` | The photo just taken: Retake, Save, Share |
| `Blarf/PhotoMode/` | Filters on a photo from the library: faces found with Vision, flat props and Core Image warps. `PhotoTest.swift` renders every filter in the simulator (see its comment) |
| `Blarf/SplashView.swift` | The animated splash; `Blarf-Info.plist` holds the still launch screen it starts from |
| `Blarf/Camera/FaceCamera.swift` | The AR session, and the render-thread code that puts the chosen filter on the face |
| `Blarf/Camera/PhotoSaver.swift` | Saves to Photos with add-only permission |
| `Blarf/Filters/FaceFilter.swift` | The filter base class, face landmarks (`FaceSpot`) and shared parts |
| `Blarf/Filters/WarpFilters.swift`, `Blarf/Camera/Warp.metal` | Funhouse-mirror filters: a screen pass that bulges or pinches spots on the face |
| `Blarf/Filters/SquishyFilter.swift` | Drag the face to stretch it; strokes are pinned to the face and drawn by the squish pass in `Warp.metal` |
| `Blarf/Filters/FilterCatalog.swift` | The list of filters, in picker order |
| `Blarf/Filters/*Filter.swift` | One file per filter |
| `Blarf/PrivacyInfo.xcprivacy` | Privacy manifest: no tracking, no data collected |

## Adding a filter

1. Make a `FaceFilter` subclass in `Blarf/Filters/`.
2. In `makeNode`, build the props in face space (meters; +y up, +z out of the nose). Add
   `Parts.occluder(device:)` so props hide behind the face. Any `ARSCNFaceGeometry` in the tree is
   kept matched to the face for you.
3. In `update`, drive props from expressions: `face.amount(.jawOpen)`, `.browInnerUp`,
   `.eyeBlinkLeft`, `.mouthSmileLeft`, `.cheekPuff`, `.tongueOut` and the rest of ARKit's blend shapes.
4. Add it to `FilterCatalog.all`.

The landmark positions in `FaceSpot` are estimates; tune them by eye on a phone.

## Ideas for next

- Video recording (ARSCNView + AVAssetWriter, or ReplayKit)
- Face paint: a texture drawn in ARKit's face UV layout on `Parts.faceMesh`
