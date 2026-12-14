import SwiftUI

struct ContentView: View {
    @StateObject private var camera = FaceCamera()
    @Environment(\.scenePhase) private var scenePhase

    @State private var selected = FilterCatalog.startingId
    @State private var flash = false
    @State private var toast: String?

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
                if let toast {
                    Text(toast)
                        .font(.headline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
                if let problem = camera.problem {
                    Text(problem)
                        .multilineTextAlignment(.center)
                        .padding(12)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                }
                FilterPicker(selected: $selected)
                ShutterButton(action: takePhoto)
                    .disabled(!camera.isSupported)
            }
            .padding(.bottom, 8)
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .onAppear {
            camera.use(FilterCatalog.filter(id: selected))
            camera.start()
        }
        .onChange(of: selected) { _, id in
            camera.use(FilterCatalog.filter(id: id))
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
            do {
                try await PhotoSaver.save(image)
                show("Saved to Photos")
            } catch PhotoSaver.Failure.notAllowed {
                show("Allow Photos in Settings to save")
            } catch {
                show("Couldn't save that one")
            }
        }
    }

    private func show(_ message: String) {
        withAnimation { toast = message }
        Task {
            try? await Task.sleep(for: .seconds(1.8))
            withAnimation { if toast == message { toast = nil } }
        }
    }
}

/// The row of filters along the bottom.
private struct FilterPicker: View {
    @Binding var selected: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(FilterCatalog.all) { filter in
                    Button {
                        selected = filter.id
                        UISelectionFeedbackGenerator().selectionChanged()
                    } label: {
                        VStack(spacing: 4) {
                            Text(filter.icon)
                                .font(.system(size: 34))
                                .frame(width: 64, height: 64)
                                .background(.ultraThinMaterial, in: Circle())
                                .overlay(Circle().stroke(selected == filter.id ? Color.yellow : .clear, lineWidth: 3))
                            Text(filter.name)
                                .font(.caption.bold())
                                .foregroundStyle(.white)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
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
