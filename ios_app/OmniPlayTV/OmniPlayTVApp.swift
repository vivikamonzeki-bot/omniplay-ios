import SwiftUI

@main
struct OmniPlayTVApp: App {
    @StateObject private var store = PlaybackStore.shared

    var body: some Scene {
        WindowGroup {
            Group {
                if store.isLoggedIn {
                    HomeView()
                } else {
                    LoginView()
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}

