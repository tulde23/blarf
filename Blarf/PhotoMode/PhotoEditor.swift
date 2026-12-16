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
    @State private var kept: [String] = []
    @State private var amounts: [String: Double] = [:]  // each warp's slider
    @State private var result: UIImage?
    @State private var finished: Finished?

    /// The filters to draw, each with its slider.
    private var wearing: [Worn] {
        (kept.filter { $0 != selected } + [selected]).map { Worn(id: $0, amount: amounts[$0] ?? Strength.normal) }
    }

    private struct Worn: Equatable {
        let id: String
        let amount: Double
    }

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
                    Text("Couldn't find a face in this one. Try a photo where a person, cat or dog is close up and looking at the camera.")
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

            if phase == .ready, PhotoCatalog.filter(id: selected).isWarp {
                SillySlider(amount: Binding { amounts[selected] ?? Strength.normal } set: { amounts[selected] = $0 })
            }

            FilterPicker(items: PhotoCatalog.choices, selected: $selected, kept: $kept)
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
        .task {
            #if DEBUG
            if let id = ProcessInfo.processInfo.environment["BLARF_PHOTO_WEAR"] { selected = id }
            #endif
            await findFaces()
        }
        .task(id: Drawing(wearing: wearing, ready: phase == .ready)) { await render() }
        .fullScreenCover(item: $finished) { done in
            PhotoPreview(taken: .photo(done.image), againTitle: "Back") { finished = nil }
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
            #if DEBUG
            if let brought = PhotoTest.broughtFaces { return (image, brought) }
            #endif
            return (image, (try? PhotoFaces.find(in: image)) ?? [])
        }.value
        guard let found, !found.1.isEmpty else {
            phase = .noFaces
            return
        }
        upright = found.0
        faces = found.1
        phase = .ready
    }

    /// A change to any of this redraws the photo.
    private struct Drawing: Equatable {
        let wearing: [Worn]
        let ready: Bool
    }

    private func render() async {
        guard phase == .ready, let upright else { return }
        // Dragging the slider asks again and again; a newer ask cancels this one while it waits.
        try? await Task.sleep(for: .milliseconds(15))
        guard !Task.isCancelled else { return }
        let faces = faces
        let filters = wearing.map { (filter: PhotoCatalog.filter(id: $0.id), amount: $0.amount) }
        let image = await Task.detached(priority: .userInitiated) {
            PhotoRender.apply(filters, to: upright, faces: faces)
        }.value
        if !Task.isCancelled { result = image }
    }
}
