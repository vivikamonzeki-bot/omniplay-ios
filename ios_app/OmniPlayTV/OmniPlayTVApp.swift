import SwiftUI

@main
struct OmniPlayTVApp: App {
    @StateObject private var store = PlaybackStore.shared

    private var previewMode: String? {
        if let idx = CommandLine.arguments.firstIndex(of: "-previewScreen"),
           idx + 1 < CommandLine.arguments.count {
            return CommandLine.arguments[idx + 1]
        }
        return nil
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let p = previewMode {
                    if p == "login" {
                        LoginView()
                    } else {
                        HomeView(previewScreen: p)
                    }
                } else if store.isLoggedIn {
                    HomeView()
                } else {
                    LoginView()
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}
