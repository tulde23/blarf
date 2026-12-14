import SwiftUI

struct ContentView: View {
    @StateObject private var camera = FaceCamera()
    @Environment(\.scenePhase) private var scenePhase

    @State private var selected = FilterCatalog.startingId
    @State private var flash = false
    /// The photo just taken, shown in PhotoPreview until it's closed.
    @State private var photo: TakenPhoto?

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
                FilterPicker(selected: $selected)
                ShutterButton(action: takePhoto)
                    .disabled(!camera.isSupported)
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

/// The filters along the bottom, as a carousel: whichever filter sits in the middle, right above
/// the shutter, is the one on your face. Swipe to change it (it snaps, with a tick for each
/// filter), or tap one to bring it to the middle. Its name shows above the row.
private struct FilterPicker: View {
    @Binding var selected: String
    /// The filter scrolled to the middle; drives `selected`.
    @State private var centered: String?

    private let size: CGFloat = 64
    private let spacing: CGFloat = 14

    var body: some View {
        VStack(spacing: 10) {
            Text(FilterCatalog.filter(id: selected).name)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(.black)
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .background(Color.yellow, in: Capsule())
                .contentTransition(.opacity)
                .animation(.snappy, value: selected)
                .accessibilityHidden(true)

            GeometryReader { geo in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: spacing) {
                        ForEach(FilterCatalog.all) { filter in
                            let isCentered = filter.id == selected
                            Button {
                                withAnimation(.snappy) { centered = filter.id }
                            } label: {
                                Text(filter.icon)
                                    .font(.system(size: 34))
                                    .frame(width: size, height: size)
                                    .background(.ultraThinMaterial, in: Circle())
                                    .overlay(Circle().stroke(isCentered ? Color.yellow : .clear, lineWidth: 3))
                                    .scaleEffect(isCentered ? 1.12 : 0.88)
                                    .opacity(isCentered ? 1 : 0.8)
                                    .animation(.snappy, value: isCentered)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(filter.name)
                            .accessibilityAddTraits(isCentered ? .isSelected : [])
                        }
                    }
                    .scrollTargetLayout()
                }
                // Room either side so the first and last filters can reach the middle.
                .contentMargins(.horizontal, (geo.size.width - size) / 2, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $centered, anchor: .center)
            }
            .frame(height: size * 1.15)
        }
        .onAppear { centered = selected }
        .onChange(of: centered) { _, id in
            guard let id, id != selected else { return }
            selected = id
            UISelectionFeedbackGenerator().selectionChanged()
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
