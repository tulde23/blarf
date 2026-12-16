import AVFoundation
import PhotosUI
import SwiftUI

struct ContentView: View {
    @StateObject private var camera = FaceCamera()
    @Environment(\.scenePhase) private var scenePhase

    @State private var selected = FilterCatalog.startingId
    /// Filters kept on while swiping to more.
    @State private var kept: [String] = []
    @State private var amounts: [String: Double] = [:]  // each warp's slider
    @State private var flash = false
    /// The photo or video just taken, shown in PhotoPreview until it's closed.
    @State private var taken: JustTaken?

    @State private var recording = false
    /// They know to hold the button for a video.
    @AppStorage("hasRecorded") private var hasRecorded = false
    @State private var note: String?

    /// A photo from the library, being sillied up in PhotoEditor.
    @State private var picked: PhotosPickerItem?
    @State private var editing: PickedPhoto?

    /// A finger squishing the face, with the Squishy filter on.
    @State private var squishing = false
    private var squishy: SquishyFilter { FilterCatalog.squishy }
    private var isSquishy: Bool { wearing.contains(squishy.id) }

    private var wearing: [String] { kept.filter { $0 != selected } + [selected] }

    private struct PickedPhoto: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    private struct JustTaken: Identifiable {
        let id = UUID()
        let taken: Taken
    }

    var body: some View {
        ZStack {
            if camera.isSupported {
                CameraView(camera: camera).ignoresSafeArea()
                    .gesture(squishDrag, including: isSquishy ? .all : .none)
            } else {
                Text("Blarf needs an iPhone with Face ID to track your face.")
                    .multilineTextAlignment(.center)
                    .padding(32)
            }

            Color.white
                .opacity(flash ? 0.85 : 0)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 16) {
                if isSquishy {
                    squishBar
                }
                Spacer()
                if let message = camera.problem ?? note ?? (hasRecorded || !camera.isSupported ? nil : "Tap for a photo, hold for a video") {
                    Text(message)
                        .multilineTextAlignment(.center)
                        .padding(12)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                }
                if !recording {
                    let sized = FilterCatalog.filter(id: selected)
                    if let start = sized.startingAmount {
                        SillySlider(amount: Binding { amounts[sized.id] ?? start } set: {
                            amounts[sized.id] = $0
                            sized.amount = $0
                        })
                    }
                    FilterPicker(items: FilterCatalog.choices, selected: $selected, kept: $kept)
                }
                ShutterButton(recording: recording, onTap: takePhoto, onHold: startVideo, onRelease: stopVideo)
                    .disabled(!camera.isSupported)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .leading) {
                        PhotosPicker(selection: $picked, matching: .images) {
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 54, height: 54)
                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .accessibilityLabel("Put filters on a photo")
                        .padding(.leading, 32)
                        .opacity(recording ? 0 : 1)
                        .disabled(recording)
                    }
                    .fullScreenCover(item: $editing) { photo in
                        PhotoEditor(source: photo.image) { editing = nil }
                    }
            }
            .padding(.bottom, 8)
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .fullScreenCover(item: $taken) { just in
            PhotoPreview(taken: just.taken) {
                taken = nil
                VideoFiles.forget()
            }
        }
        .onAppear {
            #if DEBUG
            playScene()
            #endif
            camera.use(wearing.map(FilterCatalog.filter))
            camera.start()
        }
        .onChange(of: wearing) { old, new in
            camera.use(new.map(FilterCatalog.filter))
            if new.contains(squishy.id), !old.contains(squishy.id) { squishy.reset() }
        }
        .task(id: recording) {
            // A minute is the longest video.
            guard recording, (try? await Task.sleep(for: .seconds(ShutterButton.longest))) != nil else { return }
            stopVideo()
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                // The system picker hands over only this one photo: no library permission.
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    note = nil
                    camera.pause()
                    editing = PickedPhoto(image: image)
                } else {
                    note = "Couldn't open that photo. Try another one?"
                }
                picked = nil
            }
        }
        .onChange(of: editing == nil) { _, closed in
            if closed { camera.start() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                camera.start()
            } else if phase == .background {
                stopVideo()
                camera.pause()
            }
        }
    }

    /// Drag on the face to stretch it (Squishy only).
    private var squishDrag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { drag in
                if !squishing {
                    squishing = true
                    squishy.fingerDown(at: drag.startLocation)
                }
                squishy.fingerMoved(to: drag.location)
            }
            .onEnded { _ in
                squishing = false
                squishy.fingerUp()
            }
    }

    private var squishBar: some View {
        HStack {
            Text("Drag your face to squish it!")
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
            Spacer()
            Button {
                squishy.reset()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Label("Reset", systemImage: "arrow.counterclockwise")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .foregroundStyle(.white)
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    private func takePhoto() {
        let image = camera.snapshot()
        note = nil
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        Task {
            flash = true
            try? await Task.sleep(for: .milliseconds(60))
            withAnimation(.easeOut(duration: 0.3)) { flash = false }
        }

        Task {
            // Let the flash land before the preview slides up.
            try? await Task.sleep(for: .milliseconds(180))
            taken = JustTaken(taken: .photo(image))
        }
    }

    private func startVideo() {
        // Asked the first time. If they say no, videos are silent.
        guard AVCaptureDevice.authorizationStatus(for: .audio) != .notDetermined else {
            Task {
                _ = await AVCaptureDevice.requestAccess(for: .audio)
                note = "Ready! Hold the button to record."
            }
            return
        }
        do {
            try camera.startRecording(sound: AVCaptureDevice.authorizationStatus(for: .audio) == .authorized)
            note = nil
            hasRecorded = true
            recording = true
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        } catch {
            note = "That video didn't work. Try again?"
        }
    }

    private func stopVideo() {
        let size = camera.view.bounds.size
        camera.stopRecording { file in
            recording = false
            if let file {
                taken = JustTaken(taken: .video(file, size: size))
            } else {
                note = "That video didn't work. Try again?"
            }
        }
    }

    #if DEBUG
    /// Sets the screen up the way a launch asked for, for the store's screenshots. See StandIn.
    private func playScene() {
        guard StandIn.wanted != nil else { return }
        if let last = StandIn.wearing.last {
            selected = last
            kept = StandIn.wearing.dropLast()
        }
        if let amount = StandIn.amount {
            amounts[selected] = amount
            FilterCatalog.filter(id: selected).amount = amount
        }
        Task {
            try? await Task.sleep(for: .seconds(5))  // after the splash
            switch StandIn.scene {
            case "video":
                startVideo()
            case "clip":
                startVideo()
                try? await Task.sleep(for: .seconds(3))
                stopVideo()
            case "photo":
                takePhoto()
            case "edit":
                if let picture = StandIn.wanted?.picture { editing = PickedPhoto(image: picture) }
            case "squish":
                let screen = camera.view.bounds.size
                // The nose, then a corner of the mouth, as shares of the screen.
                for (x1, y1, x2, y2) in [(0.5, 0.5375, 0.73, 0.504), (0.407, 0.6167, 0.27, 0.583)] {
                    squishy.fingerDown(at: CGPoint(x: x1 * screen.width, y: y1 * screen.height))
                    for step in 0...30 {
                        let part = Double(step) / 30
                        squishy.fingerMoved(to: CGPoint(x: (x1 + (x2 - x1) * part) * screen.width, y: (y1 + (y2 - y1) * part) * screen.height))
                        try? await Task.sleep(for: .milliseconds(30))
                    }
                    squishy.fingerUp()
                    try? await Task.sleep(for: .milliseconds(300))
                }
            case "all":
                await photographEverything()
            default: break
            }
        }
    }

    /// Every filter (or just BLARF_ONLY="bald,beard"), the ones with a slider at both ends, and some piles, as pictures in "out" in
    /// the stand-in's folder. Then quits.
    private func photographEverything() async {
        let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["BLARF_STAND_IN"] ?? "/tmp").appendingPathComponent("out")
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        func shoot(_ ids: [String], as name: String) async {
            kept = Array(ids.dropLast())
            selected = ids[ids.count - 1]
            try? await Task.sleep(for: .milliseconds(1500))
            try? camera.snapshot().jpegData(compressionQuality: 0.9)?.write(to: out.appendingPathComponent("\(name).jpg"))
        }
        let only = ProcessInfo.processInfo.environment["BLARF_ONLY"]?.split(separator: ",").map(String.init)
        for filter in FilterCatalog.all where only?.contains(filter.id) ?? true {
            await shoot([filter.id], as: filter.id)
            guard let start = filter.startingAmount else { continue }
            filter.amount = 0
            await shoot([filter.id], as: "\(filter.id)-least")
            filter.amount = 1
            await shoot([filter.id], as: "\(filter.id)-most")
            filter.amount = start
        }
        if only != nil { exit(0) }
        await shoot(["googly", "fancy", "bigmouth", "bunny"], as: "pile1")
        await shoot(["robot", "hearts", "royal", "bighead"], as: "pile2")
        exit(0)
    }
    #endif
}

/// Tap for a photo; hold for a video, which runs until you let go.
private struct ShutterButton: View {
    let recording: Bool
    let onTap: () -> Void
    let onHold: () -> Void
    let onRelease: () -> Void

    /// Seconds.
    static let longest = 60.0

    /// Resets itself even when iOS takes the touch away (an alert, a call).
    @GestureState private var pressing = false
    @State private var held = false
    @State private var wait: Task<Void, Never>?
    @State private var done = 0.0
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        ZStack {
            Circle().stroke(.white, lineWidth: 5).frame(width: 78, height: 78)
            if recording {
                Circle().trim(from: 0, to: done)
                    .stroke(.red, lineWidth: 5)
                    .rotationEffect(.degrees(-90))
                    .frame(width: 78, height: 78)
            }
            Circle().fill(recording ? .red : .white)
                .frame(width: recording ? 40 : 64, height: recording ? 40 : 64)
                .animation(.snappy, value: recording)
        }
        .opacity(isEnabled ? 1 : 0.5)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0).updating($pressing) { _, pressing, _ in pressing = true })
        .onChange(of: pressing) { _, down in
            if down {
                held = false
                wait = Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    guard !Task.isCancelled else { return }
                    held = true
                    onHold()
                }
            } else {
                wait?.cancel()
                held ? onRelease() : onTap()
            }
        }
        .onChange(of: recording) { _, on in
            done = 0
            if on { withAnimation(.linear(duration: Self.longest)) { done = 1 } }
        }
        .accessibilityElement()
        .accessibilityLabel(recording ? "Stop the video" : "Take photo")
        .accessibilityAddTraits(.isButton)
        // Holding is hard with VoiceOver, so there it's one tap to stop and a separate action to start.
        .accessibilityAction { recording ? onRelease() : onTap() }
        .accessibilityAction(named: "Record a video") { onHold() }
    }
}
