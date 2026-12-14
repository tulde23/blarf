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

    private struct TakenPhoto: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    var body: some View {
        ZStack {
            if camera.isSupported {
                CameraView(camera: camera).ignoresSafeArea()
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
