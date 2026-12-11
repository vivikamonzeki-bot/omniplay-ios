import SwiftUI
import AVKit
import CoreMedia

struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let v = AVRoutePickerView()
        v.activeTintColor = .cyan
        v.tintColor = .white
        return v
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

struct PlayerView: View {
    let payload: PlayerLaunchPayload
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = PlaybackStore.shared

    @State private var player: AVPlayer?
    @State private var currentUrl: String = ""
    @State private var currentTitle: String = ""
    @State private var currentEpIndex: Int = 0
    @State private var showVariants = false
    @State private var showSkipIntro = false
    @State private var nextEpCountdown: Int? = nil
    @State private var nextEpDismissed = false
    @State private var timerTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            } else {
                ProgressView("Carregando stream...")
                    .tint(.cyan)
                    .foregroundStyle(.white)
            }

            VStack {
                HStack(spacing: 12) {
                    Button {
                        saveAndDismiss()
                    } label: {
                        Label("Voltar", systemImage: "chevron.left")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(.ultraThinMaterial)
                            .clipShape(Capsule())
                    }

                    Text(currentTitle)
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Spacer()

                    if payload.variants.count > 1 {
                        Button("Qualidade") {
                            showVariants = true
                        }
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.cyan.opacity(0.25))
                        .foregroundStyle(.cyan)
                        .clipShape(Capsule())
                    }

                    AirPlayButton()
                        .frame(width: 34, height: 34)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                Spacer()

                HStack {
                    if showSkipIntro && !payload.isLive && payload.kind == "series" {
                        Button("⏭ Pular Abertura (+85s)") {
                            if let p = player {
                                let cur = p.currentTime().seconds
                                p.seek(to: CMTime(seconds: cur + 85, preferredTimescale: 1))
                            }
                            showSkipIntro = false
                        }
                        .font(.caption.bold())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Color.black.opacity(0.8))
                        .foregroundStyle(.white)
                        .overlay(Capsule().stroke(Color.cyan, lineWidth: 1))
                        .clipShape(Capsule())
                    }

                    Spacer()

                    if let secs = nextEpCountdown, hasNextEp {
                        VStack(alignment: .trailing, spacing: 8) {
                            Text("⏭ Próximo episódio em \(secs)s")
                                .font(.caption.bold())
                                .foregroundStyle(.white)
                            HStack(spacing: 8) {
                                Button("Assistir Agora") {
                                    playNextEpisode()
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.red)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())

                                Button("Cancelar") {
                                    nextEpDismissed = true
                                    nextEpCountdown = nil
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.white.opacity(0.15))
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                            }
                        }
                        .padding(12)
                        .background(Color.black.opacity(0.85))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cyan.opacity(0.7), lineWidth: 1))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 26)
            }
        }
        .onAppear {
            currentTitle = payload.title
            currentEpIndex = payload.episodeIndex
            startPlayback(urlStr: payload.url, resumeSec: payload.resumeSec)
        }
        .onDisappear {
            timerTask?.cancel()
            saveProgressNow()
            player?.pause()
            player = nil
        }
        .confirmationDialog("Escolher Sinal / Qualidade", isPresented: $showVariants) {
            ForEach(payload.variants) { v in
                Button(v.name) {
                    let u = store.username
                    let p = store.password
                    let dns = store.dnsUrl
                    let newUrl = payload.isLive
                        ? "\(dns)/live/\(u)/\(p)/\(v.id).m3u8"
                        : "\(dns)/movie/\(u)/\(p)/\(v.id).\(v.ext.isEmpty ? "mp4" : v.ext)"
                    currentTitle = v.name
                    startPlayback(urlStr: newUrl, resumeSec: 0)
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
    }

    private var hasNextEp: Bool {
        !payload.isLive && currentEpIndex >= 0 && (currentEpIndex + 1) < payload.episodes.count
    }

    private func startPlayback(urlStr: String, resumeSec: Double) {
        currentUrl = urlStr
        guard let url = URL(string: urlStr) else { return }
        let avp = AVPlayer(url: url)
        player = avp
        if resumeSec > 5 && !payload.isLive {
            avp.seek(to: CMTime(seconds: resumeSec, preferredTimescale: 1))
        }
        avp.play()

        timerTask?.cancel()
        timerTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await MainActor.run {
                    guard let p = player else { return }
                    let pos = p.currentTime().seconds
                    let dur = p.currentItem?.duration.seconds ?? 0
                    if !payload.isLive && payload.kind == "series" {
                        showSkipIntro = (pos >= 5 && pos <= 180)
                    }
                    if hasNextEp && !nextEpDismissed && dur.isFinite && dur > 60 && pos > 0 && (dur - pos) <= 15 {
                        let rem = max(0, Int(ceil(dur - pos)))
                        nextEpCountdown = rem
                        if rem <= 1 {
                            playNextEpisode()
                        }
                    } else {
                        nextEpCountdown = nil
                    }
                }
            }
        }
    }

    private func playNextEpisode() {
        guard hasNextEp else { return }
        let nextIdx = currentEpIndex + 1
        let ep = payload.episodes[nextIdx]
        currentEpIndex = nextIdx
        nextEpDismissed = false
        nextEpCountdown = nil
        currentTitle = "\(payload.seriesName) • \(ep.title)"
        let url = "\(store.dnsUrl)/series/\(store.username)/\(store.password)/\(ep.id).\(ep.ext.isEmpty ? "mp4" : ep.ext)"
        startPlayback(urlStr: url, resumeSec: 0)
    }

    private func saveProgressNow() {
        guard !payload.isLive, let p = player else { return }
        let pos = p.currentTime().seconds
        let dur = p.currentItem?.duration.seconds ?? 0
        guard pos.isFinite && pos >= 5 else { return }
        let itemId = (payload.kind == "series" && currentEpIndex >= 0 && currentEpIndex < payload.episodes.count)
            ? payload.episodes[currentEpIndex].id
            : payload.streamId
        store.saveProgress(ContinueItem(
            id: itemId,
            title: currentTitle,
            kind: payload.kind,
            iconUrl: payload.iconUrl,
            streamUrl: currentUrl,
            positionSec: pos,
            durationSec: dur.isFinite ? dur : 0,
            seriesName: payload.seriesName,
            updatedAt: Date().timeIntervalSince1970
        ))
    }

    private func saveAndDismiss() {
        saveProgressNow()
        dismiss()
    }
}

