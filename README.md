# Blarf

Silly face filters for iPhone and Android. Free, no ads, no accounts, no tracking: nothing leaves the phone.

Two native apps that look and work the same. The Android one lives in [`android/`](android) and is
described [below](#android).

The iPhone app is Swift: SwiftUI for the screen, ARKit face tracking (TrueDepth camera, so iPhone X or
later) and SceneKit for the props. Face tracking needs a real phone. In the simulator a debug build can
wear the filters on a photo instead: see `Blarf/Camera/StandIn.swift`.

## Layout

| Path | What |
| --- | --- |
| `Blarf/ContentView.swift`, `Blarf/FilterPicker.swift` | The screen: camera, filter carousel (with Add, to wear several), size slider, shutter (tap for a photo, hold for a video) |
| `Blarf/PhotoPreview.swift` | The photo or video just taken: Retake, Save, Share |
| `Blarf/PhotoMode/` | Filters on a photo from the library: faces found with Vision, flat props and Core Image warps. `PhotoTest.swift` renders every filter in the simulator (see its comment) |
| `Blarf/SplashView.swift` | The animated splash; `Blarf-Info.plist` holds the still launch screen it starts from |
| `Blarf/Camera/FaceCamera.swift` | The AR session, and the render-thread code that puts the chosen filters on the face |
| `Blarf/Camera/Face.swift` | One tracked face, as the filters see it, and the mesh that follows it (with a forehead added) |
| `Blarf/Camera/VideoRecorder.swift` | Draws the scene a second time into a video, with ARKit's microphone sound |
| `Blarf/Camera/PhotoSaver.swift` | Saves to Photos with add-only permission |
| `Blarf/Filters/FaceFilter.swift` | The filter base class, face landmarks (`FaceSpot`) and shared parts |
| `Blarf/Filters/WarpFilters.swift`, `Strength.swift`, `Blarf/Camera/ScreenBend.swift`, `Warp.metal` | Funhouse-mirror filters, their slider, and the screen passes that bulge or pinch spots on the face |
| `Blarf/Filters/SquishyFilter.swift` | Drag the face to stretch it; strokes are pinned to the face and drawn by the squish pass in `Warp.metal` |
| `Blarf/Filters/FilterCatalog.swift` | The list of filters, in picker order |
| `Blarf/Filters/HairFilters.swift`, `Blarf/Camera/FaceColors.swift` | Wigs, bald heads, unibrow and beard, and the skin and eyebrow colors they match |
| `Blarf/PhotoMode/PhotoPets.swift` | Cats and dogs in photos, found with Vision. Android uses its own two models (`PhotoPets.kt`, credits in `android/licenses`) |
| `Blarf/Filters/*Filter.swift` | One file per filter |
| `Blarf/PrivacyInfo.xcprivacy` | Privacy manifest: no tracking, no data collected |

## Adding a filter

1. Make a `FaceFilter` subclass in `Blarf/Filters/`.
2. In `makeNode`, build the props in face space (meters; +y up, +z out of the nose). Add
   `Parts.occluder(device:)` so props hide behind the face. Any `FaceMeshNode` in the tree is
   kept matched to the face for you.
3. In `update`, drive props from expressions: `face.amount(.jawOpen)`, `.browInnerUp`,
   `.eyeBlinkLeft`, `.mouthSmileLeft`, `.cheekPuff`, `.tongueOut` and the rest of ARKit's blend shapes.
4. Add it to `FilterCatalog.all`.

The landmark positions in `FaceSpot` are estimates; tune them by eye on a phone.

## Android

Kotlin and Compose, package `com.blarf.app`, Android 10 or later. Each file mirrors its Swift
twin, so a new filter is the same few lines on both sides.

| Path (in `android/app/src/main/java/com/blarf/app`) | What |
| --- | --- |
| `ui/` | The screens: splash, camera, filter carousel, photo preview and photo editor |
| `camera/` | CameraX frames, MediaPipe face tracking (points, expressions and a head position), and the OpenGL renderer |
| `scene/` | A very small SceneKit: nodes, shapes, materials, particles |
| `filters/` | The filters. Face space is meters, +x to the right of the screen, +y up, +z out of the nose |
| `photo/` | Filters on a photo you already have |

Build with `cd android && ./gradlew assembleDebug`. `FilterTestActivity` (debug builds only) renders
every filter on a still photo; its comment says how to run it.

MediaPipe normally reports usage to Google. Blarf leaves those libraries out (see the `exclude`s in
`app/build.gradle.kts`), puts do-nothing classes in their place (`com/google/android/datatransport`),
and has no internet permission at all. Keep it that way when updating MediaPipe.

## Ideas for next

- Face paint: a texture drawn in ARKit's face UV layout on `Parts.faceMesh`
