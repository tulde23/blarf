import SwiftUI

/// The animated splash, from the design canvas's artboard A. It picks up where the still launch
/// screen leaves off (the blob alone, centered on blue), then the blob hops up and blarfs a
/// rainbow that swoops down and spells BLARF!, and "Silly face filters" rises in under it.
///
/// Drawn on the design's 390×844 board, scaled to fit the screen, so every number below is in
/// the design's points. A tap skips it; with Reduce Motion it shows the last frame, still.
struct SplashView: View {
    var onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hopped = false
    @State private var pour: CGFloat = 0
    @State private var lettersIn = 0
    @State private var taglineIn = false

    private static let board = CGSize(width: 390, height: 844)
    /// The launch screen's LaunchBlob image, in screen points. store/render.py draws it.
    private static let launchBlob = CGSize(width: 147, height: 153.67)
    /// Where the blob ends up on the board.
    private static let blobCenter = CGPoint(x: 113.4, y: 216.4)
    private static let blobSize = CGSize(width: 146.7, height: 153.4)

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / Self.board.width, geo.size.height / Self.board.height)
            ZStack {
                Splash.sky
                artboard(scale: scale)
                    .frame(width: Self.board.width, height: Self.board.height)
                    .scaleEffect(scale)
                    .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: onFinish)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Blarf. Silly face filters.")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Skips the intro")
        .task { await play() }
    }

    private func artboard(scale: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            sprinkles

            ForEach(Array(Splash.streams.enumerated()), id: \.offset) { _, stream in
                stream.path
                    .trim(from: 0, to: pour)
                    .stroke(stream.color, style: StrokeStyle(lineWidth: 9, lineCap: .round))
            }

            // At first exactly the launch screen's picture (same size on screen, centered),
            // then it hops up to its place in the design.
            Image("LaunchBlob")
                .resizable()
                .frame(width: hopped ? Self.blobSize.width : Self.launchBlob.width / scale,
                       height: hopped ? Self.blobSize.height : Self.launchBlob.height / scale)
                .position(hopped ? Self.blobCenter : CGPoint(x: Self.board.width / 2, y: Self.board.height / 2))

            HStack(alignment: .bottom, spacing: -1) {
                ForEach(Array(Splash.word.enumerated()), id: \.offset) { index, letter in
                    RainbowLetter(text: letter.text)
                        .rotationEffect(.degrees(letter.tilt))
                        .offset(y: letter.lift)
                        .scaleEffect(index < lettersIn ? 1 : 0.001)
                }
            }
            .fixedSize()
            .offset(x: 30, y: 440)

            Text("Silly face filters")
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 8)
                .background(Capsule().fill(Splash.ink))
                .rotationEffect(.degrees(-2))
                .opacity(taglineIn ? 1 : 0)
                .offset(y: taglineIn ? 0 : 18)
                .frame(width: Self.board.width)
                .offset(y: 600)
        }
    }

    private var sprinkles: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(Splash.sprinkles.enumerated()), id: \.offset) { _, dot in
                Circle()
                    .fill(dot.color)
                    .frame(width: dot.radius * 2, height: dot.radius * 2)
                    .position(dot.center)
            }
        }
        .frame(width: Self.board.width, height: Self.board.height)
    }

    @MainActor
    private func play() async {
        if reduceMotion {
            hopped = true
            pour = 1
            lettersIn = Splash.word.count
            taglineIn = true
            if await wait(1500) { onFinish() }
            return
        }
        guard await wait(150) else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) { hopped = true }
        guard await wait(350) else { return }
        withAnimation(.timingCurve(0.3, 0.6, 0.4, 1, duration: 1.1)) { pour = 1 }
        guard await wait(950) else { return }
        for count in 1...Splash.word.count {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { lettersIn = count }
            guard await wait(150) else { return }
        }
        withAnimation(.easeOut(duration: 0.45)) { taglineIn = true }
        guard await wait(1100) else { return }
        onFinish()
    }

    /// Sleeps; false if the splash was dismissed meanwhile.
    private func wait(_ milliseconds: Int) async -> Bool {
        (try? await Task.sleep(for: .milliseconds(milliseconds))) != nil
    }
}

/// One letter of BLARF!: rainbow stripes inside, a dark outline, and a hard drop shadow.
private struct RainbowLetter: View {
    let text: String
    private let font = Font.system(size: 88, weight: .black, design: .rounded)

    var body: some View {
        ZStack {
            Text(text).font(font).foregroundStyle(Splash.ink).offset(x: 4, y: 4)
            ForEach(0..<12, id: \.self) { step in
                let angle = Double(step) / 12 * 2 * .pi
                Text(text).font(font).foregroundStyle(Splash.ink)
                    .offset(x: cos(angle) * 2.5, y: sin(angle) * 2.5)
            }
            Text(text).font(font).foregroundStyle(Splash.stripes)
        }
    }
}

/// The splash's look, from the design canvas.
private enum Splash {
    static let sky = Color("LaunchBackground")
    static let ink = Color(hex: 0x2A1846)

    static let rainbow: [Color] = [0xFF4D6D, 0xFF8C42, 0xFFD23F, 0x3CCF91, 0x4D9FFF, 0x9B5DE5].map { Color(hex: $0) }

    /// Hard-edged horizontal bands, top to bottom.
    static let stripes: LinearGradient = {
        var stops: [Gradient.Stop] = []
        for (i, color) in rainbow.enumerated() {
            stops.append(.init(color: color, location: CGFloat(i) / 6))
            stops.append(.init(color: color, location: CGFloat(i + 1) / 6))
        }
        return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
    }()

    static let word: [(text: String, tilt: Double, lift: CGFloat)] = [
        ("B", -8, 0), ("L", 5, -8), ("A", -4, 0), ("R", 7, -6), ("F", -6, 0), ("!", 6, -10),
    ]

    /// The six bands of the stream, from the blob's mouth, out to the right, and down onto the B.
    static let streams: [(path: Path, color: Color)] = {
        let curves: [[CGFloat]] = [
            [151, 213, 280, 200, 352, 290, 318, 372, 292, 432, 150, 418, 66, 462],
            [151, 220, 272, 210, 340, 294, 308, 368, 284, 424, 146, 410, 64, 452],
            [151, 227, 264, 220, 328, 298, 298, 364, 276, 416, 142, 402, 62, 442],
            [151, 234, 256, 230, 316, 302, 288, 360, 268, 408, 138, 394, 60, 432],
            [151, 241, 248, 240, 304, 306, 278, 356, 260, 400, 134, 386, 58, 422],
            [151, 248, 240, 250, 292, 310, 268, 352, 252, 392, 130, 378, 56, 412],
        ]
        return zip(curves, rainbow).map { c, color in
            var path = Path()
            path.move(to: CGPoint(x: c[0], y: c[1]))
            path.addCurve(to: CGPoint(x: c[6], y: c[7]), control1: CGPoint(x: c[2], y: c[3]), control2: CGPoint(x: c[4], y: c[5]))
            path.addCurve(to: CGPoint(x: c[12], y: c[13]), control1: CGPoint(x: c[8], y: c[9]), control2: CGPoint(x: c[10], y: c[11]))
            return (path, color)
        }
    }()

    static let sprinkles: [(center: CGPoint, radius: CGFloat, color: Color)] = {
        let white = Color.white.opacity(0.6)
        return [
            (CGPoint(x: 52, y: 90), 7, white), (CGPoint(x: 330, y: 96), 5, white),
            (CGPoint(x: 350, y: 200), 6, Color(hex: 0xFFD23F)), (CGPoint(x: 24, y: 330), 5, Color(hex: 0xFFD23F)),
            (CGPoint(x: 350, y: 690), 7, white), (CGPoint(x: 40, y: 720), 6, Color(hex: 0xFF7EB6)),
            (CGPoint(x: 200, y: 780), 4, white), (CGPoint(x: 310, y: 770), 5, Color(hex: 0x3CCF91)),
        ]
    }()
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
