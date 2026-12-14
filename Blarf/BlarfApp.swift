import SwiftUI

@main
struct BlarfApp: App {
    @State private var showSplash = true

    init() {
        #if DEBUG
        PhotoTest.runIfAsked()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                // The camera starts up underneath while the splash plays.
                ContentView()
                if showSplash {
                    SplashView {
                        withAnimation(.easeOut(duration: 0.35)) { showSplash = false }
                    }
                    .transition(.opacity)
                    .zIndex(1)
                }
            }
        }
    }
}
