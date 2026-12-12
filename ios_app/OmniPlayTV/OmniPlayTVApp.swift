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
                    } else if p == "player" {
                        PlayerView(payload: PlayerLaunchPayload(
                            title: "Globo SP FHD • Teste HLS Ao Vivo",
                            streamId: "16",
                            kind: "live",
                            iconUrl: "",
                            url: "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8",
                            fallbackUrl: "",
                            isLive: true,
                            resumeSec: 0,
                            seriesName: "",
                            variants: [
                                StreamItem(id: "16", name: "Globo SP FHD", categoryId: "1", ext: "m3u8", iconUrl: "", kind: "live", num: "16"),
                                StreamItem(id: "17", name: "Globo SP HD", categoryId: "1", ext: "m3u8", iconUrl: "", kind: "live", num: "17")
                            ],
                            episodes: [],
                            episodeIndex: -1
                        ))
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
