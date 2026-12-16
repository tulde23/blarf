import SwiftUI

@main
struct BlarfApp: App {
    @State private var showSplash = true

    init() {
        #if DEBUG
        PhotoTest.runIfAsked()
        #endif
        VideoFiles.forget()  // one left from last time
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
