import PhotosUI
import SwiftUI

struct ContentView: View {
    @StateObject private var camera = FaceCamera()
    @Environment(\.scenePhase) private var scenePhase

    @State private var selected = FilterCatalog.startingId
    @State private var flash = false
    /// The photo just taken, shown in PhotoPreview until it's closed.
    @State private var photo: TakenPhoto?

    /// A photo from the library, being sillied up in PhotoEditor.
    @State private var picked: PhotosPickerItem?
    @State private var editing: TakenPhoto?

    /// A finger squishing the face, with the Squishy filter on.
    @State private var squishing = false
    private var squishy: SquishyFilter? { FilterCatalog.filter(id: "squishy") as? SquishyFilter }
    private var isSquishy: Bool { selected == "squishy" }

    private struct TakenPhoto: Identifiable {
        let id = UUID()
        let image: UIImage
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
                if let problem = camera.problem {
                    Text(problem)
                        .multilineTextAlignment(.center)
                        .padding(12)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                }
                FilterPicker(items: FilterCatalog.choices, selected: $selected)
                ShutterButton(action: takePhoto)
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
                    }
                    .fullScreenCover(item: $editing) { photo in
                        PhotoEditor(source: photo.image) { editing = nil }
                    }
            }
            .padding(.bottom, 8)
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .fullScreenCover(item: $photo) { taken in
            PhotoPreview(image: taken.image) { photo = nil }
        }
        .onAppear {
            camera.use(FilterCatalog.filter(id: selected))
            camera.start()
        }
        .onChange(of: selected) { _, id in
            camera.use(FilterCatalog.filter(id: id))
            if id == "squishy" { squishy?.reset() }
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                // The system picker hands over only this one photo: no library permission.
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    camera.pause()
                    editing = TakenPhoto(image: image)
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
                    squishy?.fingerDown(at: drag.startLocation)
                }
                squishy?.fingerMoved(to: drag.location)
            }
            .onEnded { _ in
                squishing = false
                squishy?.fingerUp()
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
                squishy?.reset()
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
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        Task {
            flash = true
            try? await Task.sleep(for: .milliseconds(60))
            withAnimation(.easeOut(duration: 0.3)) { flash = false }
        }

        Task {
            // Let the flash land before the preview slides up.
            try? await Task.sleep(for: .milliseconds(180))
            photo = TakenPhoto(image: image)
        }
    }
}

private struct ShutterButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().stroke(.white, lineWidth: 5).frame(width: 78, height: 78)
                Circle().fill(.white).frame(width: 64, height: 64)
            }
        }
        .accessibilityLabel("Take photo")
    }
}
