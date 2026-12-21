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
///
/// Add keeps the filter on while you swipe to more. The kept ones wait above as small bubbles;
/// tap a bubble to take it off.
struct FilterPicker: View {
    let items: [FilterChoice]
    @Binding var selected: String
    @Binding var kept: [String]
    /// The filter scrolled to the middle; drives `selected`.
    @State private var centered: String?

    /// How many can be kept: as many chips as fit across in one row, with the one in the middle
    /// making at most eight at once.
    private var mostKept: Int { min(7, max(1, Int((rowWidth - 2 * chipMargin + chipSpacing) / (chipWidth + chipSpacing)))) }
    @State private var rowWidth: CGFloat = 390
    private let chipWidth: CGFloat = 64
    private let chipSpacing: CGFloat = 8
    private let chipMargin: CGFloat = 12
    private let size: CGFloat = 64
    private let spacing: CGFloat = 14

    var body: some View {
        VStack(spacing: 10) {
            if !kept.isEmpty { bubbles }
            HStack(spacing: 8) {
                Text(items.first { $0.id == selected }?.name ?? "")
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
                    .background(Color.yellow, in: Capsule())
                    .contentTransition(.opacity)
                    .accessibilityHidden(true)
                if selected != items.first?.id, !kept.contains(selected), kept.count < mostKept {
                    Button("+ Add") {
                        withAnimation(.snappy) { kept.append(selected) }
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color(hex: 0xFF7EB6), lineWidth: 2))
                }
            }
            .font(.system(.headline, design: .rounded).weight(.bold))
            .animation(.snappy, value: selected)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }

            GeometryReader { geo in
                ScrollView(.horizontal, showsIndicators: false) {
                    // Not lazy: a lazy row guesses its widths and can start off-center.
                    HStack(spacing: spacing) {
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
                .scrollClipDisabled()  // room for the middle one's ring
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

    /// The filters kept on.
    /// The kept filters, in one centred row (`mostKept` makes sure they fit).
    private var bubbles: some View {
        HStack(spacing: chipSpacing) {
            ForEach(kept.compactMap { id in items.first { $0.id == id } }) { item in
                Button {
                    withAnimation(.snappy) { kept.removeAll { $0 == item.id } }
                } label: {
                    HStack(spacing: 6) {
                        Text(item.icon).font(.system(size: 20))
                        Image(systemName: "xmark").font(.system(size: 12, weight: .bold))
                    }
                    .frame(width: chipWidth)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color(hex: 0xFF7EB6), lineWidth: 2))
                }
                .foregroundStyle(.white)
                .accessibilityLabel("Take off \(item.name)")
            }
        }
    }
}

/// Smaller to bigger, for the filters that bend the face. The middle is the real face. See Strength.
struct SillySlider: View {
    @Binding var amount: Double

    var body: some View {
        HStack(spacing: 10) {
            Text("Small")
            Slider(value: $amount)
                .tint(.yellow)
                .accessibilityLabel("How big")
            Text("Big")
        }
        .font(.system(.subheadline, design: .rounded).weight(.bold))
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.horizontal, 24)
    }
}
