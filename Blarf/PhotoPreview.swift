import SwiftUI

/// The photo just taken, from the design canvas's artboard E: Retake, Save and Share.
///
/// Nothing is saved until Save is tapped. Share hands the picture to iOS's own share sheet
/// (Messages, AirDrop, ...); Blarf itself still never touches the network.
struct PhotoPreview: View {
    let image: UIImage
    /// The left button: "Retake" after the camera, "Back" from the photo editor.
    var againTitle = "Retake"
    var onClose: () -> Void

    @State private var saving = SaveState.idle

    private enum SaveState: Equatable {
        case idle, working, saved
        case failed(String)
    }

    private static let night = Color(hex: 0x160F26)
    private static let ink = Color(hex: 0x2A1846)
    private static let pink = Color(hex: 0xFF7EB6)
    private static let sun = Color(hex: 0xFFD23F)

    var body: some View {
        VStack(spacing: 18) {
            header
            photo
            buttons
            if case .failed(let message) = saving {
                Text(message)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(Self.sun)
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Self.night.ignoresSafeArea())
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        ZStack {
            Text("Ha! Nice one.")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .rotationEffect(.degrees(-2))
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
    }

    private var photo: some View {
        Image(uiImage: image)
            .resizable()
            .aspectRatio(image.size, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(.white, lineWidth: 4))
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Self.pink)
                    .offset(x: 8, y: 8)
            )
            .rotationEffect(.degrees(-1.5))
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel("Your photo")
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            Button(action: onClose) {
                Label(againTitle, systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.7), lineWidth: 3))
            }
            .foregroundStyle(.white)

            Button(action: save) {
                Label(saveTitle, systemImage: saving == .saved ? "checkmark" : "arrow.down.to.line")
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18))
            }
            .foregroundStyle(Self.ink)
            .disabled(saving == .working || saving == .saved)

            ShareLink(item: Image(uiImage: image),
                      preview: SharePreview("My Blarf photo", image: Image(uiImage: image))) {
                Label("Share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Self.sun, in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(Self.ink, lineWidth: 3))
                    .background(RoundedRectangle(cornerRadius: 18).fill(Self.pink).offset(x: 4, y: 4))
            }
            .foregroundStyle(Self.ink)
        }
        .font(.system(size: 17, weight: .bold, design: .rounded))
        .labelStyle(.titleAndIcon)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private var saveTitle: String {
        switch saving {
        case .idle, .failed: "Save"
        case .working: "Saving"
        case .saved: "Saved!"
        }
    }

    private func save() {
        withAnimation { saving = .working }
        Task {
            do {
                try await PhotoSaver.save(image)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                withAnimation { saving = .saved }
            } catch PhotoSaver.Failure.notAllowed {
                withAnimation { saving = .failed("Blarf isn't allowed to add to Photos. Turn it on in Settings › Blarf › Photos.") }
            } catch {
                withAnimation { saving = .failed("Couldn't save that one. Try again?") }
            }
        }
    }
}
