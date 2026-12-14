import SwiftUI

/// One entry in a filter carousel: the live camera's filters, or the photo editor's.
struct FilterChoice: Identifiable, Hashable {
    let id: String
    let name: String
    let icon: String
}

/// The filters along the bottom, as a carousel: whichever filter sits in the middle, right above
/// the shutter, is the one on your face. Swipe to change it (it snaps, with a tick for each
/// filter), or tap one to bring it to the middle. Its name shows above the row.
struct FilterPicker: View {
    let items: [FilterChoice]
    @Binding var selected: String
    /// The filter scrolled to the middle; drives `selected`.
    @State private var centered: String?

    private let size: CGFloat = 64
    private let spacing: CGFloat = 14

    var body: some View {
        VStack(spacing: 10) {
            Text(items.first { $0.id == selected }?.name ?? "")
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
                        ForEach(items) { filter in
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
