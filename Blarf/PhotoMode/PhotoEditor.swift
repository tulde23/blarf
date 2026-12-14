import SwiftUI

/// Filters on a photo you already have (issue #1). Finds the faces once, then redraws the photo
/// whenever the filter changes; Next goes to the same Save/Share preview as the camera.
/// Everything happens on the phone.
struct PhotoEditor: View {
    let source: UIImage
    var onClose: () -> Void

    @State private var upright: CGImage?
    @State private var faces: [PhotoFace] = []
    @State private var phase = Phase.finding
    @State private var selected = "bignose"
    @State private var result: UIImage?
    @State private var finished: Finished?

    private enum Phase { case finding, ready, noFaces }

    private struct Finished: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    private static let night = Color(hex: 0x160F26)

    var body: some View {
        VStack(spacing: 16) {
            header
            ZStack {
                Image(uiImage: result ?? source)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .accessibilityLabel("Your photo")
                switch phase {
                case .finding:
                    ProgressView("Looking for faces…")
                        .padding(18)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                case .noFaces:
                    Text("Couldn't find a face in this one. Try a photo where faces are big and looking at the camera.")
                        .font(.system(.headline, design: .rounded))
                        .multilineTextAlignment(.center)
                        .padding(18)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, 24)
                case .ready:
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            FilterPicker(items: PhotoCatalog.choices, selected: $selected)
                .disabled(phase != .ready)
                .opacity(phase == .ready ? 1 : 0.4)

            Button {
                if let result { finished = Finished(image: result) }
            } label: {
                Label("Next", systemImage: "arrow.right")
                    .labelStyle(.titleAndIcon)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Color(hex: 0xFFD23F), in: RoundedRectangle(cornerRadius: 18))
                    .foregroundStyle(Color(hex: 0x2A1846))
            }
            .disabled(phase != .ready || result == nil)
            .padding(.horizontal, 20)
        }
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(Self.night.ignoresSafeArea())
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
        .task { await findFaces() }
        .onChange(of: selected) { _, _ in Task { await render() } }
        .fullScreenCover(item: $finished) { done in
            PhotoPreview(image: done.image, againTitle: "Back") { finished = nil }
        }
    }

    private var header: some View {
        ZStack {
            Text("Silly up a photo")
                .font(.system(size: 22, weight: .bold, design: .rounded))
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .bold))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.14), in: Circle())
                }
                .accessibilityLabel("Back to the camera")
                Spacer()
            }
        }
        .padding(.horizontal, 20)
    }

    private func findFaces() async {
        let source = source
        let found: (CGImage, [PhotoFace])? = await Task.detached(priority: .userInitiated) {
            guard let image = source.uprightCGImage() else { return nil }
            return (image, (try? PhotoFaces.find(in: image)) ?? [])
        }.value
        guard let found, !found.1.isEmpty else {
            phase = .noFaces
            return
        }
        upright = found.0
        faces = found.1
        phase = .ready
        await render()
    }

    private func render() async {
        guard let upright, !faces.isEmpty else { return }
        let filter = PhotoCatalog.filter(id: selected)
        let faces = faces
        let wanted = selected
        let image = await Task.detached(priority: .userInitiated) {
            PhotoRender.apply(filter, to: upright, faces: faces)
        }.value
        // A newer pick may have come in while this one was drawing.
        if wanted == selected { result = image }
    }
}
