import SwiftUI

struct HomeView: View {
    var previewScreen: String? = nil
    @StateObject private var store = PlaybackStore.shared

    @State private var liveItems: [StreamItem] = []
    @State private var vodItems: [StreamItem] = []
    @State private var seriesItems: [StreamItem] = []
    @State private var cachedLiveGroups: [GroupedItem] = []
    @State private var cachedVodGroups: [GroupedItem] = []
    @State private var cachedSeriesGroups: [GroupedItem] = []

    @State private var gamesMatches: [GameMatchItem] = []
    @State private var selectedLeague: String = "Todos Jogos"
    @State private var profiles: [CloudProfile] = []
    @State private var notices: [NoticeItem] = []
    @State private var isLoadingCatalog = true

    @State private var currentTab: String = "live" // "live", "games", "vod", "series", "continue", "favorites"
    @State private var showSearch = false
    @State private var searchText = ""
    @State private var playerPayload: PlayerLaunchPayload?

    // Modals
    @State private var selectedVodGroup: GroupedItem?
    @State private var selectedSeriesItem: StreamItem?
    @State private var seriesEpisodes: [EpisodeItem] = []
    @State private var selectedLiveGroup: GroupedItem?
    @State private var verMaisTitle: String = ""
    @State private var verMaisItems: [GroupedItem] = []
    @State private var showVerMais = false

    @State private var showSettingsSheet = false
    @State private var showProfilesSheet = false
    @State private var showNoticesSheet = false
    @State private var showReferralSheet = false
    @State private var showSpeedtestSheet = false
    @State private var showRandomSheet = false
    @State private var speedResultText = ""
    @State private var isTestingSpeed = false
    @State private var referralInfo: ReferralInfo?

    var isKids: Bool { (previewScreen == "kids") || store.activeProfile.isKids }

    var body: some View {
        ZStack {
            // LAYER 0: Fundo idêntico ao Android (ou Estádio / Mundo Kids)
            backdropLayer

            // LAYER 1: Joca Mascote à direita (igual Android)
            if currentTab != "games" && !isKids {
                VStack {
                    HStack {
                        Spacer()
                        Image("joca_mascote")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 230)
                            .shadow(color: Color.red.opacity(0.4), radius: 22)
                            .padding(.trailing, 34)
                            .padding(.top, 20)
                    }
                    Spacer()
                }
                .allowsHitTesting(false)
            }

            // LAYER 2: Conteúdo Principal (ou Tela de Jogos)
            if currentTab == "games" {
                gamesStageView
                    .padding(.leading, 72)
            } else {
                mainStageView
                    .padding(.leading, 72)
            }

            // LAYER 3: Rail Lateral Flutuante Esquerdo (idêntico ao Android)
            HStack {
                leftRail
                Spacer()
            }
            .padding(.leading, 10)

            // LAYER 4: Barra Superior Direita + Busca
            VStack {
                HStack(spacing: 8) {
                    if showSearch {
                        searchBarView
                            .padding(.leading, 68)
                    } else {
                        Spacer()
                        topClusterBar
                    }
                }
                .padding(.top, 26)
                .padding(.trailing, 20)
                Spacer()
            }

            // Loading Pill do Joca
            if isLoadingCatalog {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        HStack(spacing: 10) {
                            Image("joca_syncing_catalog")
                                .resizable()
                                .scaledToFill()
                                .frame(width: 68, height: 38)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    ProgressView().scaleEffect(0.7).tint(.cyan)
                                    Text("Joca atualizando catálogo...")
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                }
                                Text("Canais, Filmes 4K & Séries")
                                    .font(.caption2)
                                    .foregroundStyle(.cyan)
                            }
                        }
                        .padding(10)
                        .background(Color(red: 0.04, green: 0.07, blue: 0.13).opacity(0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cyan.opacity(0.5), lineWidth: 1))
                        .padding(16)
                    }
                }
            }
        }
        .task {
            if let p = previewScreen {
                applyPreviewSampleData(screen: p)
            } else {
                await loadAllData(force: false)
            }
        }
        .fullScreenCover(item: $playerPayload) { payload in
            PlayerView(payload: payload)
        }
        .sheet(item: $selectedVodGroup) { grp in
            VodDetailSheet(group: grp) { url, variant in
                selectedVodGroup = nil
                playerPayload = PlayerLaunchPayload(
                    title: variant.name,
                    streamId: variant.id,
                    kind: "vod",
                    iconUrl: variant.iconUrl,
                    url: url,
                    fallbackUrl: "",
                    isLive: false,
                    resumeSec: 0,
                    seriesName: "",
                    variants: grp.variants,
                    episodes: [],
                    episodeIndex: -1
                )
            }
        }
        .sheet(item: $selectedSeriesItem) { ser in
            SeriesDetailSheet(series: ser, episodes: seriesEpisodes) { ep, idx in
                selectedSeriesItem = nil
                let url = "\(store.dnsUrl)/series/\(store.username)/\(store.password)/\(ep.id).\(ep.ext.isEmpty ? "mp4" : ep.ext)"
                playerPayload = PlayerLaunchPayload(
                    title: "\(ser.name) • \(ep.title)",
                    streamId: ep.id,
                    kind: "series",
                    iconUrl: ser.iconUrl,
                    url: url,
                    fallbackUrl: "",
                    isLive: false,
                    resumeSec: 0,
                    seriesName: ser.name,
                    variants: [],
                    episodes: seriesEpisodes,
                    episodeIndex: idx
                )
            }
        }
        .sheet(item: $selectedLiveGroup) { grp in
            LiveSubchannelsSheet(group: grp) { ch in
                selectedLiveGroup = nil
                let url = "\(store.dnsUrl)/live/\(store.username)/\(store.password)/\(ch.id).m3u8"
                playerPayload = PlayerLaunchPayload(
                    title: ch.name,
                    streamId: ch.id,
                    kind: "live",
                    iconUrl: ch.iconUrl,
                    url: url,
                    fallbackUrl: "",
                    isLive: true,
                    resumeSec: 0,
                    seriesName: "",
                    variants: grp.variants,
                    episodes: [],
                    episodeIndex: -1
                )
            }
        }
        .sheet(isPresented: $showVerMais) {
            VerMaisGridSheet(title: verMaisTitle, items: verMaisItems) { g in
                showVerMais = false
                handleGroupClick(g)
            }
        }
        .overlay {
            if showSettingsSheet {
                ModalBackdrop(onDismiss: { showSettingsSheet = false }) {
                    SettingsSheet(
                        liveCount: liveItems.count,
                        vodCount: vodItems.count,
                        seriesCount: seriesItems.count,
                        onSpeedtest: {
                            showSettingsSheet = false
                            showSpeedtestSheet = true
                            runSpeedtestNow()
                        },
                        onReferral: {
                            showSettingsSheet = false
                            showReferralSheet = true
                            Task { referralInfo = await ApiService.shared.fetchReferral(username: store.username) }
                        },
                        onNotices: {
                            showSettingsSheet = false
                            showNoticesSheet = true
                        },
                        onLogout: {
                            showSettingsSheet = false
                            store.logout()
                        },
                        onClose: { showSettingsSheet = false }
                    )
                }
            } else if showNoticesSheet {
                ModalBackdrop(onDismiss: { showNoticesSheet = false }) {
                    NoticesSheet(
                        notices: notices,
                        liveCount: liveItems.count,
                        vodCount: vodItems.count,
                        seriesCount: seriesItems.count,
                        onClose: { showNoticesSheet = false }
                    )
                }
            } else if showProfilesSheet {
                ModalBackdrop(onDismiss: { showProfilesSheet = false }) {
                    ProfilesSheet(
                        profiles: profiles,
                        activeId: store.activeProfile.id,
                        onSelect: { prof in
                            store.setActiveProfile(prof)
                            showProfilesSheet = false
                        },
                        onClose: { showProfilesSheet = false }
                    )
                }
            }
        }
        .sheet(isPresented: $showReferralSheet) { ReferralSheet(info: referralInfo) }
        .sheet(isPresented: $showSpeedtestSheet) {
            SpeedtestSheet(isTesting: $isTestingSpeed, resultText: $speedResultText) { runSpeedtestNow() }
        }
        .sheet(isPresented: $showRandomSheet) {
            RandomPickerSheet(vod: cachedVodGroups, series: cachedSeriesGroups) { picked in
                showRandomSheet = false
                handleGroupClick(picked)
            }
        }
    }

    // MARK: - Backdrop Layer
    private var backdropLayer: some View {
        Group {
            if currentTab == "games" {
                Image("joca_stadium_freekick")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(Color(red: 0.02, green: 0.04, blue: 0.06).opacity(0.55))
            } else if isKids {
                Image("joca_kids_world")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(
                        LinearGradient(
                            colors: [Color(red: 0.02, green: 0.04, blue: 0.08).opacity(0.75), Color.black.opacity(0.35)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            } else {
                Image("hero_bg")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(
                        LinearGradient(
                            colors: [Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.92), Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.45)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            }
        }
    }

    // MARK: - Floating Left Rail
    private var leftRail: some View {
        VStack(spacing: 2) {
            railButton(icon: "magnifyingglass", active: showSearch, color: .cyan) {
                withAnimation { showSearch.toggle() }
            }
            railButton(icon: "tv", active: currentTab == "live", color: .red) { currentTab = "live" }
            railButton(icon: "sportscourt", active: currentTab == "games", color: .green) { currentTab = "games" }
            railButton(icon: "face.smiling", active: isKids, color: .orange) {
                let next = !store.activeProfile.isKids
                store.setActiveProfile(CloudProfile(id: store.activeProfile.id, name: next ? "Kids" : "Principal", avatar: "joca", isKids: next, isDefault: !next))
            }
            railButton(icon: "film", active: currentTab == "vod", color: .cyan) { currentTab = "vod" }
            railButton(icon: "play.rectangle.on.rectangle", active: currentTab == "series", color: .purple) { currentTab = "series" }
            railButton(icon: "shield.lefthalf.filled", active: currentTab == "heroes", color: .red) { currentTab = "heroes" }
            railButton(icon: "clock.arrow.circlepath", active: currentTab == "continue", color: .cyan) { currentTab = "continue" }
            railButton(icon: "star.fill", active: currentTab == "favorites", color: .yellow) { currentTab = "favorites" }
            railButton(icon: "square.grid.2x2", active: false, color: .cyan) {
                verMaisTitle = row1Title
                verMaisItems = currentRow1Items
                showVerMais = true
            }
            railButton(icon: "arrow.clockwise", active: false, color: .cyan) {
                Task { await loadAllData(force: true) }
            }
            railButton(icon: "gearshape.fill", active: false, color: .gray) {
                showSettingsSheet = true
            }
            railButton(icon: "rectangle.portrait.and.arrow.right", active: false, color: .red) {
                store.logout()
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .frame(width: 40)
        .background(Color(red: 0.04, green: 0.06, blue: 0.12).opacity(0.94))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
        .padding(.vertical, 10)
    }

    private func railButton(icon: String, active: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(active ? .white : color.opacity(0.88))
                .frame(width: 24, height: 22)
                .background(active ? color.opacity(0.92) : Color.clear)
                .clipShape(Circle())
        }
    }

    // MARK: - Top Right Cluster
    private var topClusterBar: some View {
        let vencDisplay = !store.vencimento.isEmpty ? store.vencimento : (previewScreen != nil ? "27/02/2027" : "")
        return HStack(spacing: 8) {
            HStack(spacing: 5) {
                Image("omniplay_badge")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 18, height: 18)
                    .clipShape(Circle())
                HStack(spacing: 0) {
                    Text("Omni").font(.caption2.bold()).foregroundStyle(.white)
                    Text("Play").font(.caption2.bold()).foregroundStyle(.red)
                }
                Text("TV")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(.red)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Color.red.opacity(0.15))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.red.opacity(0.45), lineWidth: 0.9))
            }
            if !vencDisplay.isEmpty {
                Text("Vence \(vencDisplay)")
                    .font(.system(size: 10))
                    .foregroundStyle(Color(white: 0.78))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(Color(red: 0.08, green: 0.11, blue: 0.19))
                    .clipShape(Capsule())
            }
            if let url = URL(string: store.renewUrl), !store.renewUrl.isEmpty {
                Link("RENOVAR", destination: url)
                    .font(.system(size: 9, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Color.green)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
            Button { showNoticesSheet = true } label: {
                Image(systemName: "bell.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.yellow)
                    .frame(width: 24, height: 24)
                    .background(Color(red: 0.07, green: 0.10, blue: 0.18))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.yellow.opacity(0.45), lineWidth: 1))
            }
            Button { showProfilesSheet = true } label: {
                HStack(spacing: 4) {
                    Image(systemName: "pawprint.fill").font(.system(size: 9)).foregroundStyle(.cyan)
                    Text(isKids ? "Kids ▾" : "\(store.activeProfile.name) ▾")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color(red: 0.07, green: 0.10, blue: 0.19))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.purple.opacity(0.55), lineWidth: 1))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Color(red: 0.04, green: 0.07, blue: 0.13).opacity(0.92))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1))
    }

    private var searchBarView: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.cyan)
            TextField("Buscar canal, filme ou série...", text: $searchText)
                .font(.subheadline)
                .foregroundStyle(.white)
            Button {
                searchText = ""
                withAnimation { showSearch = false }
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.gray)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color(red: 0.05, green: 0.08, blue: 0.14).opacity(0.95))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.cyan.opacity(0.5), lineWidth: 1))
    }

    // MARK: - Main Stage (Hero + 2 Carousels)
    private var mainStageView: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                // Hero Section (compact like Android)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 7) {
                        HStack(spacing: 0) {
                            Text("Omni")
                                .font(.system(size: 26, weight: .black))
                                .foregroundStyle(.white)
                            Text("Play")
                                .font(.system(size: 26, weight: .black))
                                .foregroundStyle(.red)
                        }
                        Text("TV")
                            .font(.caption.bold())
                            .foregroundStyle(.red)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.red.opacity(0.15))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Color.red.opacity(0.45), lineWidth: 1))
                    }
                    Text(isKids ? "🌈 Mundo Kids do Joca" : "Canais ao vivo, Filmes 4K e Séries com o Joca")
                        .font(.caption)
                        .foregroundStyle(.gray)

                    HStack(spacing: 8) {
                        Button {
                            if let first = currentRow1Items.first { handleGroupClick(first) }
                        } label: {
                            Text("▶  Assistir Agora")
                                .font(.caption.bold())
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Color.red)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        Button {
                            verMaisTitle = row1Title
                            verMaisItems = currentRow1Items
                            showVerMais = true
                        } label: {
                            Text("Categorias")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.black.opacity(0.55))
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Color.cyan.opacity(0.45), lineWidth: 1))
                        }
                        Button {
                            currentTab = "favorites"
                        } label: {
                            Text("☆  Favoritar")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.black.opacity(0.55))
                                .foregroundStyle(.yellow)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Color.yellow.opacity(0.5), lineWidth: 1))
                        }
                        Button {
                            currentTab = "games"
                        } label: {
                            Text("📅  Guia TV")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.black.opacity(0.55))
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Color.cyan.opacity(0.45), lineWidth: 1))
                        }
                        Button {
                            showRandomSheet = true
                        } label: {
                            Text("🎲  Surpreenda-me")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.black.opacity(0.55))
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Color.purple.opacity(0.6), lineWidth: 1))
                        }
                    }
                }
                .padding(.top, 38)

                // Row 1
                carouselSection(
                    title: row1Title,
                    items: currentRow1Items,
                    isPoster: (currentTab != "live")
                )

                // Row 2
                if !currentRow2Items.isEmpty {
                    carouselSection(
                        title: row2Title,
                        items: currentRow2Items,
                        isPoster: true
                    )
                }
            }
            .padding(.trailing, 16)
            .padding(.bottom, 18)
        }
    }

    private func carouselSection(title: String, items: [GroupedItem], isPoster: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Spacer()
                if !items.isEmpty {
                    Button {
                        verMaisTitle = title
                        verMaisItems = items
                        showVerMais = true
                    } label: {
                        Text("Ver mais ›")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(.cyan)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 3.5)
                            .background(Color(red: 0.05, green: 0.08, blue: 0.15).opacity(0.88))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Color.cyan.opacity(0.45), lineWidth: 1))
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(items.prefix(25)) { g in
                        Button {
                            handleGroupClick(g)
                        } label: {
                            if isPoster {
                                PosterCard(title: g.displayTitle, iconUrl: g.primary.iconUrl, badge: g.variants.count > 1 ? "\(g.variants.count)v" : nil)
                            } else {
                                LiveCard(
                                    title: g.displayTitle,
                                    iconUrl: g.primary.iconUrl,
                                    signals: g.variants.count,
                                    isPinned: store.isPinned(g.primary.id)
                                )
                            }
                        }
                        .contextMenu {
                            if g.kind == "live" {
                                Button(store.isPinned(g.primary.id) ? "Desafixar do Topo" : "Fixar no Topo (Top 5)") {
                                    _ = store.togglePinChannel(g.primary.id)
                                    recomputeLiveOrder()
                                }
                            }
                            if g.kind == "live" || g.kind == "vod" || g.kind == "series" {
                                Button(store.isFavorite(id: g.primary.id, kind: g.kind) ? "Remover Favorito" : "Favoritar") {
                                    store.toggleFavorite(FavoriteItem(id: g.primary.id, name: g.displayTitle, categoryId: g.primary.categoryId, ext: g.primary.ext, iconUrl: g.primary.iconUrl, kind: g.kind))
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Jogos de Hoje Stage (Estádio + Ligas à Esquerda + Partidas à Direita — idêntico ao Android)
    private var gamesStageView: some View {
        HStack(spacing: 12) {
            // Ligas à esquerda (card com logo em cima + nome embaixo)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 8) {
                    let uniqueLeagues = Array(Set(gamesMatches.map { $0.league })).sorted()
                    let leagueItems: [(name: String, logo: String)] = [("Todos Jogos", "")] + uniqueLeagues.map { lg in
                        let logo = gamesMatches.first(where: { $0.league == lg && !$0.leagueLogo.isEmpty })?.leagueLogo ?? ""
                        return (lg, logo)
                    }
                    ForEach(leagueItems, id: \.name) { item in
                        let isSel = (selectedLeague == item.name)
                        Button {
                            selectedLeague = item.name
                        } label: {
                            VStack(spacing: 5) {
                                if item.name == "Todos Jogos" {
                                    Image(systemName: "soccerball")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundStyle(.green)
                                } else if !item.logo.isEmpty {
                                    AsyncImage(url: URL(string: item.logo)) { img in
                                        img.resizable().scaledToFit()
                                    } placeholder: {
                                        Image(systemName: "trophy.fill").foregroundStyle(.yellow)
                                    }
                                    .frame(width: 26, height: 26)
                                } else {
                                    Image(systemName: "sportscourt.fill")
                                        .font(.system(size: 16))
                                        .foregroundStyle(.cyan)
                                }
                                Text(item.name)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 10)
                            .background(Color(red: 0.04, green: 0.07, blue: 0.12).opacity(isSel ? 0.85 : 0.72))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(isSel ? Color.cyan : Color.white.opacity(0.14), lineWidth: isSel ? 1.8 : 1)
                            )
                        }
                    }
                }
            }
            .frame(width: 152)

            // Partidas à direita (idêntico ao Android)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 8) {
                    let filtered = selectedLeague == "Todos Jogos" ? gamesMatches : gamesMatches.filter { $0.league == selectedLeague }
                    if filtered.isEmpty {
                        Text("Nenhum jogo encontrado.").foregroundStyle(.gray).padding(.top, 40)
                    } else {
                        ForEach(filtered) { m in
                            Button {
                                playSportsMatch(m)
                            } label: {
                                HStack(spacing: 10) {
                                    // Esquerda: Logo da liga + Nome + Data/Hora
                                    HStack(spacing: 8) {
                                        if !m.leagueLogo.isEmpty {
                                            AsyncImage(url: URL(string: m.leagueLogo)) { img in
                                                img.resizable().scaledToFit()
                                            } placeholder: {
                                                Circle().fill(Color.white.opacity(0.15))
                                            }
                                            .frame(width: 22, height: 22)
                                        }
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(m.league)
                                                .font(.system(size: 10))
                                                .foregroundStyle(Color(white: 0.72))
                                                .lineLimit(1)
                                            Text(m.timeLabel)
                                                .font(.system(size: 10.5, weight: .bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .frame(width: 150, alignment: .leading)

                                    // Time Casa + Escudo
                                    HStack(spacing: 6) {
                                        Text(m.teamHome)
                                            .font(.system(size: 11.5, weight: .bold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                            .frame(maxWidth: .infinity, alignment: .trailing)
                                        if !m.homeLogo.isEmpty {
                                            AsyncImage(url: URL(string: m.homeLogo)) { img in
                                                img.resizable().scaledToFit()
                                            } placeholder: {
                                                Circle().fill(Color.white.opacity(0.1))
                                            }
                                            .frame(width: 24, height: 24)
                                        }
                                    }
                                    .frame(maxWidth: .infinity)

                                    // Placar / VS + Pill Ao vivo / Em breve
                                    VStack(spacing: 3) {
                                        Text(m.status == "pre" ? "VS" : "\(m.scoreHome) x \(m.scoreAway)")
                                            .font(.system(size: 13, weight: .black))
                                            .foregroundStyle(.white)
                                        Text(m.statusLabel)
                                            .font(.system(size: 8.5, weight: .bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(m.status == "live" ? Color.red : (m.status == "pre" ? Color.green : Color.gray.opacity(0.6)))
                                            .clipShape(Capsule())
                                    }
                                    .frame(width: 78)

                                    // Escudo + Time Visitante
                                    HStack(spacing: 6) {
                                        if !m.awayLogo.isEmpty {
                                            AsyncImage(url: URL(string: m.awayLogo)) { img in
                                                img.resizable().scaledToFit()
                                            } placeholder: {
                                                Circle().fill(Color.white.opacity(0.1))
                                            }
                                            .frame(width: 24, height: 24)
                                        }
                                        Text(m.teamAway)
                                            .font(.system(size: 11.5, weight: .bold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .frame(maxWidth: .infinity)

                                    // Sininho para jogos em breve
                                    if m.status == "pre" {
                                        Image(systemName: "bell.fill")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.yellow)
                                            .frame(width: 24, height: 24)
                                            .background(Color.black.opacity(0.45))
                                            .clipShape(Circle())
                                            .overlay(Circle().stroke(Color.yellow.opacity(0.45), lineWidth: 1))
                                    } else {
                                        Spacer().frame(width: 24)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(Color(red: 0.04, green: 0.06, blue: 0.11).opacity(0.76))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.15), lineWidth: 1))
                            }
                        }
                    }
                }
            }
        }
        .padding(.top, 52)
        .padding(.trailing, 18)
        .padding(.bottom, 12)
    }

    // MARK: - Computed Lightweight Lists
    private var row1Title: String {
        switch currentTab {
        case "vod": return "Filmes em Destaque"
        case "series": return "Séries Mais Assistidas"
        case "continue": return "Continue de Onde Parou"
        case "favorites": return "Meus Favoritos"
        default: return "Canais Ao Vivo em Destaque"
        }
    }

    private var row2Title: String {
        switch currentTab {
        case "favorites": return "📌 Assistir Mais Tarde"
        case "vod": return "Mais Filmes 4K"
        case "series": return "Mais Séries"
        default: return "Filmes & Séries 4K"
        }
    }

    private func isKidsSafe(_ g: GroupedItem) -> Bool {
        let n = g.displayTitle.lowercased()
        if g.kind == "live" {
            return n.contains("kid") || n.contains("cartoon") || n.contains("gloob") || n.contains("disney") || n.contains("nick") || n.contains("discovery kids") || n.contains("infantil") || n.contains("desenho")
        }
        return n.contains("kid") || n.contains("infantil") || n.contains("desenho") || n.contains("anim") || n.contains("mario") || n.contains("divertida") || n.contains("toy") || n.contains("disney") || n.contains("pixar") || n.contains("frozen") || n.contains("minions") || n.contains("moana") || n.contains("peppa") || n.contains("patrulha") || n.contains("bob esponja")
    }

    private var currentRow1Items: [GroupedItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        var base: [GroupedItem]
        switch currentTab {
        case "vod": base = cachedVodGroups
        case "series": base = cachedSeriesGroups
        case "continue":
            base = store.continueList.map { c in
                let name = (c.kind == "series" && !c.seriesName.isEmpty) ? c.seriesName : c.title
                let st = StreamItem(id: c.id, name: name, categoryId: "continue", ext: "mp4", iconUrl: c.iconUrl, kind: c.kind, num: "")
                return GroupedItem(displayTitle: "\(name) • \(Int(c.positionSec / 60))m", primary: st, variants: [st], kind: "continue_\(c.kind)")
            }
        case "favorites":
            base = store.favorites.map { f in
                let st = StreamItem(id: f.id, name: f.name, categoryId: f.categoryId, ext: f.ext, iconUrl: f.iconUrl, kind: f.kind, num: "")
                return GroupedItem(displayTitle: f.name, primary: st, variants: [st], kind: f.kind)
            }
        default: base = cachedLiveGroups
        }
        if isKids { base = base.filter { isKidsSafe($0) } }
        if q.isEmpty { return base }
        return base.filter { $0.displayTitle.localizedCaseInsensitiveContains(q) }
    }

    private var currentRow2Items: [GroupedItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        var base: [GroupedItem]
        switch currentTab {
        case "continue": base = []
        case "favorites":
            base = store.watchlist.map { w in
                let st = StreamItem(id: w.id, name: w.name, categoryId: w.categoryId, ext: w.ext, iconUrl: w.iconUrl, kind: w.kind, num: "")
                return GroupedItem(displayTitle: w.name, primary: st, variants: [st], kind: w.kind)
            }
        case "vod": base = Array(cachedVodGroups.dropFirst(25))
        case "series": base = Array(cachedSeriesGroups.dropFirst(25))
        default: base = Array(cachedVodGroups.prefix(40)) + Array(cachedSeriesGroups.prefix(20))
        }
        if isKids { base = base.filter { isKidsSafe($0) } }
        if q.isEmpty { return base }
        return base.filter { $0.displayTitle.localizedCaseInsensitiveContains(q) }
    }

    // MARK: - Actions
    private func handleGroupClick(_ g: GroupedItem) {
        if g.kind.hasPrefix("continue_") {
            if let c = store.continueList.first(where: { $0.id == g.primary.id }) {
                playerPayload = PlayerLaunchPayload(
                    title: (c.kind == "series" && !c.seriesName.isEmpty) ? c.seriesName : c.title,
                    streamId: c.id,
                    kind: c.kind,
                    iconUrl: c.iconUrl,
                    url: c.streamUrl,
                    fallbackUrl: "",
                    isLive: false,
                    resumeSec: c.positionSec,
                    seriesName: c.seriesName,
                    variants: [],
                    episodes: [],
                    episodeIndex: -1
                )
            }
            return
        }
        if g.kind == "vod" {
            selectedVodGroup = g
        } else if g.kind == "series" {
            openSeries(g.primary)
        } else if g.variants.count > 1 {
            selectedLiveGroup = g
        } else {
            let ch = g.primary
            let url = "\(store.dnsUrl)/live/\(store.username)/\(store.password)/\(ch.id).m3u8"
            playerPayload = PlayerLaunchPayload(
                title: ch.name,
                streamId: ch.id,
                kind: "live",
                iconUrl: ch.iconUrl,
                url: url,
                fallbackUrl: "",
                isLive: true,
                resumeSec: 0,
                seriesName: "",
                variants: g.variants,
                episodes: [],
                episodeIndex: -1
            )
        }
    }

    private func openSeries(_ ser: StreamItem) {
        Task {
            seriesEpisodes = await ApiService.shared.fetchSeriesEpisodes(seriesId: ser.id, dns: store.dnsUrl, username: store.username, password: store.password)
            selectedSeriesItem = ser
        }
    }

    private func playSportsMatch(_ m: GameMatchItem) {
        let hint = m.channelHint.lowercased()
        let matchCh = liveItems.first { !hint.isEmpty && $0.name.lowercased().contains(hint) }
            ?? liveItems.first { $0.name.lowercased().contains("sportv") || $0.name.lowercased().contains("premiere") || $0.name.lowercased().contains("espn") }
        guard let ch = matchCh else { return }
        let url = "\(store.dnsUrl)/live/\(store.username)/\(store.password)/\(ch.id).m3u8"
        playerPayload = PlayerLaunchPayload(
            title: "\(m.teamHome) x \(m.teamAway) • \(ch.name)",
            streamId: ch.id,
            kind: "live",
            iconUrl: ch.iconUrl,
            url: url,
            fallbackUrl: "",
            isLive: true,
            resumeSec: 0,
            seriesName: "",
            variants: [ch],
            episodes: [],
            episodeIndex: -1
        )
    }

    private func runSpeedtestNow() {
        isTestingSpeed = true
        speedResultText = "Medindo velocidade do servidor..."
        Task {
            let res = await ApiService.shared.runSpeedtest()
            let tier: String = res.mbps >= 25 ? "Ideal p/ 4K UHD" : (res.mbps >= 10 ? "Ideal p/ Full HD" : (res.mbps >= 4 ? "Ideal p/ HD" : "Conexão lenta"))
            speedResultText = String(format: "🚀 %.1f Mbps (%@)\n📶 Ping: %d ms", res.mbps, tier, res.pingMs)
            isTestingSpeed = false
        }
    }

    private func recomputeLiveOrder() {
        let pinned = Set(store.pinnedChannels)
        cachedLiveGroups = cachedLiveGroups.sorted { a, b in
            let aPin = pinned.contains(a.primary.id)
            let bPin = pinned.contains(b.primary.id)
            if aPin != bPin { return aPin }
            return false
        }
    }

    private func loadAllData(force: Bool) async {
        isLoadingCatalog = true
        let u = store.username
        let p = store.password
        let dns = store.dnsUrl
        async let liveRaw = ApiService.shared.fetchCatalog(action: "get_live_streams", dns: dns, username: u, password: p, forceRefresh: force)
        async let vodRaw = ApiService.shared.fetchCatalog(action: "get_vod_streams", dns: dns, username: u, password: p, forceRefresh: force)
        async let serRaw = ApiService.shared.fetchCatalog(action: "get_series", dns: dns, username: u, password: p, forceRefresh: force)
        async let gamesRaw = ApiService.shared.fetchGamesToday()
        async let profRaw = ApiService.shared.fetchProfiles(username: u)
        async let notRaw = ApiService.shared.fetchNotices()

        let (l, v, s, g, pr, no) = await (liveRaw, vodRaw, serRaw, gamesRaw, profRaw, notRaw)
        let pinnedSet = Set(store.pinnedChannels)

        // Processa agrupamento pesado fora da UI principal!
        let parsed = await Task.detached(priority: .userInitiated) {
            let lItems = l.map { StreamItem(id: "\($0["stream_id"] ?? "")", name: ($0["name"] as? String) ?? "", categoryId: "\($0["category_id"] ?? "")", ext: "m3u8", iconUrl: ($0["stream_icon"] as? String) ?? "", kind: "live", num: "\($0["num"] ?? "")") }
            let vItems = v.map { StreamItem(id: "\($0["stream_id"] ?? "")", name: ($0["name"] as? String) ?? "", categoryId: "\($0["category_id"] ?? "")", ext: ($0["container_extension"] as? String) ?? "mp4", iconUrl: ($0["stream_icon"] as? String) ?? "", kind: "vod", num: "") }
            let sItems = s.map { StreamItem(id: "\($0["series_id"] ?? "")", name: ($0["name"] as? String) ?? "", categoryId: "\($0["category_id"] ?? "")", ext: "mp4", iconUrl: ($0["cover"] as? String) ?? "", kind: "series", num: "") }

            func cleanLive(_ raw: String) -> String {
                let noQual = raw.replacingOccurrences(of: "\\b(4K|UHD|FHD|HD|SD|H265|HEVC|H\\.265)\\b", with: "", options: [.regularExpression, .caseInsensitive])
                    .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                    .trimmingCharacters(in: .whitespaces)
                let low = noQual.lowercased()
                if low.contains("globo") { return "GLOBO" }
                if low.contains("espn") { return "ESPN" }
                if low.contains("hbo") { return "HBO" }
                if low.contains("premiere") { return "PREMIERE" }
                if low.contains("sportv") { return "SPORTV" }
                if low.contains("telecine") { return "TELECINE" }
                if low.contains("fazenda") { return "A FAZENDA" }
                if low.contains("sbt") { return "SBT" }
                if low.contains("record") { return "RECORD" }
                if low.contains("band") && !low.contains("bandsports") { return "BAND" }
                if low.contains("discovery") { return "DISCOVERY" }
                if low.contains("cartoon") { return "CARTOON NETWORK" }
                return noQual
            }
            func cleanVod(_ raw: String) -> String {
                raw.replacingOccurrences(of: "\\b(4K|UHD|HDR|LEG|LEGENDADO)\\b", with: "", options: [.regularExpression, .caseInsensitive])
                    .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                    .trimmingCharacters(in: .whitespaces)
            }

            var liveMap: [String: [StreamItem]] = [:]
            var liveOrder: [String] = []
            for it in lItems {
                let c = cleanLive(it.name)
                let k = c.lowercased()
                if liveMap[k] == nil { liveOrder.append(k) }
                liveMap[k, default: []].append(it)
            }
            let lGroups = liveOrder.compactMap { k -> GroupedItem? in
                guard let arr = liveMap[k], let f = arr.first else { return nil }
                return GroupedItem(displayTitle: cleanLive(f.name), primary: f, variants: arr, kind: "live")
            }.sorted { pinnedSet.contains($0.primary.id) && !pinnedSet.contains($1.primary.id) }

            var vodMap: [String: [StreamItem]] = [:]
            var vodOrder: [String] = []
            for it in vItems {
                let c = cleanVod(it.name)
                let k = c.lowercased()
                if vodMap[k] == nil { vodOrder.append(k) }
                vodMap[k, default: []].append(it)
            }
            let vGroups = vodOrder.compactMap { k -> GroupedItem? in
                guard let arr = vodMap[k], let f = arr.first else { return nil }
                return GroupedItem(displayTitle: cleanVod(f.name), primary: f, variants: arr, kind: "vod")
            }
            let sGroups = sItems.map { GroupedItem(displayTitle: $0.name, primary: $0, variants: [$0], kind: "series") }

            return (lItems, vItems, sItems, lGroups, vGroups, sGroups)
        }.value

        liveItems = parsed.0
        vodItems = parsed.1
        seriesItems = parsed.2
        cachedLiveGroups = parsed.3
        cachedVodGroups = parsed.4
        cachedSeriesGroups = parsed.5
        gamesMatches = g
        profiles = pr
        notices = no
        isLoadingCatalog = false
    }

    private func applyPreviewSampleData(screen: String) {
        isLoadingCatalog = false
        let sampleLive = [
            ("GLOBO", "16", 321, "https://raw.githubusercontent.com/tv-logo/tv-logos/main/countries/brazil/globo-br.png"),
            ("ESPN", "42", 83, "https://raw.githubusercontent.com/tv-logo/tv-logos/main/countries/brazil/espn-br.png"),
            ("HBO", "110", 152, "https://raw.githubusercontent.com/tv-logo/tv-logos/main/countries/brazil/hbo-br.png"),
            ("PREMIERE", "50", 81, "https://raw.githubusercontent.com/tv-logo/tv-logos/main/countries/brazil/premiere-clubes-br.png"),
            ("CARTOON NETWORK", "90", 6, "https://raw.githubusercontent.com/tv-logo/tv-logos/main/countries/brazil/cartoon-network-br.png"),
            ("DISNEY CHANNEL", "92", 4, "https://raw.githubusercontent.com/tv-logo/tv-logos/main/countries/brazil/disney-channel-br.png")
        ].enumerated().map { idx, tuple in
            let vars = (0..<tuple.2).map { vi in
                StreamItem(id: "l\(idx)_\(vi)", name: "\(tuple.0) #\(vi + 1)", categoryId: "1", ext: "m3u8", iconUrl: tuple.3, kind: "live", num: tuple.1)
            }
            return GroupedItem(
                displayTitle: tuple.0,
                primary: vars[0],
                variants: vars,
                kind: "live"
            )
        }
        let sampleVod = [
            ("Homem-Aranha: Sem Volta Para Casa", "https://image.tmdb.org/t/p/w342/fVzXp3NwovUlLe7fvoRynCmBPNc.jpg"),
            ("Venom: Tempo de Carnificina", "https://image.tmdb.org/t/p/w342/rjkmN1dniUHVYAtwuV3Tji7FsDO.jpg"),
            ("Divertida Mente 2", "https://image.tmdb.org/t/p/w342/vpnVM9B6NMmQpWeZvzLvDESb2QY.jpg"),
            ("Vingadores: Ultimato 4K", "https://image.tmdb.org/t/p/w342/q6725aR8Zs4IwGMXzZT8aC8lh41.jpg"),
            ("Super Mario Bros", "https://image.tmdb.org/t/p/w342/qNBAXBIQlnOThrVvA6mA2B5ggV6.jpg"),
            ("Toy Story 4", "https://image.tmdb.org/t/p/w342/w9kR8qbmQ01HwnvK4alvnQ2ca0L.jpg")
        ].enumerated().map { idx, pair in
            GroupedItem(
                displayTitle: pair.0,
                primary: StreamItem(id: "v\(idx)", name: pair.0, categoryId: "2", ext: "mp4", iconUrl: pair.1, kind: "vod", num: ""),
                variants: [StreamItem(id: "v\(idx)", name: pair.0, categoryId: "2", ext: "mp4", iconUrl: pair.1, kind: "vod", num: "")],
                kind: "vod"
            )
        }
        liveItems = sampleLive.flatMap { $0.variants }
        vodItems = sampleVod.map { $0.primary }
        seriesItems = sampleVod.map { $0.primary }
        cachedLiveGroups = sampleLive
        cachedVodGroups = sampleVod
        cachedSeriesGroups = sampleVod
        profiles = [
            CloudProfile(id: 1, name: "Principal", avatar: "joca", isKids: false, isDefault: true),
            CloudProfile(id: 2, name: "Kids", avatar: "joca", isKids: true, isDefault: false)
        ]
        notices = [
            NoticeItem(id: 1, title: "Bem-vindo ao OmniPlay TV", message: "Catálogo 4K atualizado diariamente no iPhone e TV Box.", type: "info", createdAt: "12/12/2026")
        ]
        gamesMatches = [
            GameMatchItem(id: "g1", league: "Campeonato Português", leagueLogo: "https://a.espncdn.com/i/leaguelogos/soccer/500/14.png", teamHome: "Estoril", homeLogo: "https://a.espncdn.com/i/teamlogos/soccer/500/3749.png", teamAway: "Santa Clara", awayLogo: "https://a.espncdn.com/i/teamlogos/soccer/500/17609.png", scoreHome: "1", scoreAway: "0", status: "live", statusLabel: "Ao vivo • 83'", timeLabel: "12/12 12:30", channelHint: "ESPN"),
            GameMatchItem(id: "g2", league: "Ligue 1", leagueLogo: "https://a.espncdn.com/i/leaguelogos/soccer/500/9.png", teamHome: "Paris Saint-Germain", homeLogo: "https://a.espncdn.com/i/teamlogos/soccer/500/160.png", teamAway: "Paris FC", awayLogo: "https://a.espncdn.com/i/teamlogos/soccer/500/6711.png", scoreHome: "2", scoreAway: "0", status: "live", statusLabel: "Ao vivo • 45'+4'", timeLabel: "12/12 13:15", channelHint: "CazéTV"),
            GameMatchItem(id: "g3", league: "Premier League", leagueLogo: "https://a.espncdn.com/i/leaguelogos/soccer/500/23.png", teamHome: "Manchester City", homeLogo: "https://a.espncdn.com/i/teamlogos/soccer/500/382.png", teamAway: "Chelsea", awayLogo: "https://a.espncdn.com/i/teamlogos/soccer/500/363.png", scoreHome: "0", scoreAway: "0", status: "pre", statusLabel: "Em breve", timeLabel: "12/12 14:30", channelHint: "ESPN")
        ]
        if screen == "games" {
            currentTab = "games"
        } else if screen == "vod" {
            currentTab = "vod"
        } else if screen == "series" {
            currentTab = "series"
        } else {
            currentTab = "live"
        }
        if screen == "settings" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showSettingsSheet = true }
        } else if screen == "profiles" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showProfilesSheet = true }
        } else if screen == "notices" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showNoticesSheet = true }
        }
    }
}

// MARK: - Cards & Sheets
struct PosterCard: View {
    let title: String
    let iconUrl: String
    let badge: String?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: URL(string: iconUrl)) { img in
                img.resizable().scaledToFill()
            } placeholder: {
                Color.white.opacity(0.08)
            }
            .frame(width: 96, height: 136)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            LinearGradient(colors: [.clear, Color.black.opacity(0.85)], startPoint: .center, endPoint: .bottom)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            if let badge {
                VStack {
                    HStack {
                        Spacer()
                        Text(badge)
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.red)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    Spacer()
                }
                .padding(5)
            }

            Text(title)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .padding(6)
        }
        .frame(width: 96, height: 136)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.18), lineWidth: 1))
    }
}

struct LiveCard: View {
    let title: String
    let iconUrl: String
    let signals: Int
    let isPinned: Bool

    private var bundledBrandImage: String? {
        switch title.uppercased() {
        case "GLOBO": return "ch_globo"
        case "ESPN": return "ch_espn"
        case "HBO": return "ch_hbo"
        case "PREMIERE": return "ch_premiere"
        default: return nil
        }
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let assetName = bundledBrandImage {
                Image(assetName)
                    .resizable()
                    .scaledToFit()
                    .padding(16)
                    .frame(width: 146, height: 82)
                    .background(Color(red: 0.08, green: 0.11, blue: 0.19).opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else if !iconUrl.isEmpty {
                AsyncImage(url: URL(string: iconUrl)) { img in
                    img.resizable().scaledToFit()
                } placeholder: {
                    Text(title)
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                .padding(14)
                .frame(width: 146, height: 82)
                .background(Color(red: 0.08, green: 0.11, blue: 0.19).opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                Text(title)
                    .font(.system(size: 15, weight: .black))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(width: 146, height: 82)
                    .background(Color(red: 0.08, green: 0.11, blue: 0.19).opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            if isPinned || signals > 1 {
                VStack {
                    HStack {
                        Spacer()
                        Text(isPinned ? "📌" : "\(signals) sinais")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.red)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    Spacer()
                }
                .padding(5)
            }
        }
        .frame(width: 146, height: 82)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.2), lineWidth: 1))
    }
}

struct VerMaisGridSheet: View {
    let title: String
    let items: [GroupedItem]
    let onSelect: (GroupedItem) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 12) {
                    ForEach(items.prefix(150)) { g in
                        Button { onSelect(g) } label: {
                            PosterCard(title: g.displayTitle, iconUrl: g.primary.iconUrl, badge: g.variants.count > 1 ? "\(g.variants.count)v" : nil)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle(title)
        }
    }
}

struct ModalBackdrop<Content: View>: View {
    let onDismiss: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)
            content
                .padding(.horizontal, 26)
                .padding(.vertical, 16)
        }
    }
}

struct SettingsSheet: View {
    let liveCount: Int
    let vodCount: Int
    let seriesCount: Int
    let onSpeedtest: () -> Void
    let onReferral: () -> Void
    let onNotices: () -> Void
    let onLogout: () -> Void
    let onClose: () -> Void
    @StateObject private var store = PlaybackStore.shared
    @State private var bufferMode: String = UserDefaults.standard.string(forKey: "buffer_mode") ?? "balanced"
    @State private var cacheCleared = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("⚙️ Configurações do OmniPlay TV")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                    Spacer()
                    Button("Fechar", action: onClose)
                        .font(.caption.bold())
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Color(red: 0.06, green: 0.09, blue: 0.16))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.cyan.opacity(0.5), lineWidth: 1))
                }

                Text("📺 \(liveCount) Canais   •   🎬 \(vodCount) Filmes   •   🎞️ \(seriesCount) Séries")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(.cyan)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(Color(red: 0.08, green: 0.11, blue: 0.18))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.cyan.opacity(0.45), lineWidth: 1))

                Text("Ferramentas & Conta:")
                    .font(.caption.bold())
                    .foregroundStyle(Color(white: 0.8))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        toolPill("⚡ Rede & Mbps", stroke: .yellow, action: onSpeedtest)
                        toolPill("🎁 Indique e Ganhe", stroke: .purple, action: onReferral)
                        toolPill("🔔 Avisos", stroke: .yellow, action: onNotices)
                        if let url = URL(string: store.renewUrl), !store.renewUrl.isEmpty {
                            Link("💳 Renovar PIX", destination: url)
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color(red: 0.06, green: 0.09, blue: 0.16))
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Color.green.opacity(0.7), lineWidth: 1))
                        }
                        toolPill("🚪 Sair da Conta", stroke: .red, action: onLogout)
                    }
                }

                Text("Modo de Buffer do Player:")
                    .font(.caption.bold())
                    .foregroundStyle(Color(white: 0.8))

                HStack(spacing: 8) {
                    bufferPill("fast", label: "⚡ Instantâneo")
                    bufferPill("balanced", label: "⚖️ Equilibrado")
                    bufferPill("safe", label: "🛡️ Anti-Travamento")
                }

                Button {
                    store.setDataSaver(!store.dataSaver4G)
                } label: {
                    Text(store.dataSaver4G ? "☑ Economia de Dados no 4G/5G (priorizar HD/SD)" : "☐ Economia de Dados no 4G/5G (priorizar HD/SD)")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color(red: 0.06, green: 0.09, blue: 0.16))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.green.opacity(0.45), lineWidth: 1))
                }

                Button {
                    if let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
                        try? FileManager.default.removeItem(at: dir.appendingPathComponent("omniplay_get_live_streams.json"))
                        try? FileManager.default.removeItem(at: dir.appendingPathComponent("omniplay_get_vod_streams.json"))
                        try? FileManager.default.removeItem(at: dir.appendingPathComponent("omniplay_get_series.json"))
                    }
                    cacheCleared = true
                } label: {
                    Text(cacheCleared ? "🗑️ Cache limpo com sucesso!" : "🗑️ Limpar Cache de Imagens & Catálogo")
                        .font(.caption.bold())
                        .foregroundStyle(Color(red: 0.98, green: 0.65, blue: 0.65))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color(red: 0.17, green: 0.05, blue: 0.08).opacity(0.6))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.red.opacity(0.5), lineWidth: 1))
                }
            }
        }
        .padding(18)
        .frame(maxWidth: 640, maxHeight: 330)
        .background(
            LinearGradient(
                colors: [Color(red: 0.04, green: 0.07, blue: 0.13), Color(red: 0.08, green: 0.09, blue: 0.17)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.cyan.opacity(0.6), lineWidth: 1.8))
    }

    private func toolPill(_ title: String, stroke: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color(red: 0.06, green: 0.09, blue: 0.16))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(stroke.opacity(0.65), lineWidth: 1))
        }
    }

    private func bufferPill(_ key: String, label: String) -> some View {
        let sel = (bufferMode == key)
        return Button {
            bufferMode = key
            UserDefaults.standard.set(key, forKey: "buffer_mode")
        } label: {
            Text(label)
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(sel ? Color(red: 0.01, green: 0.52, blue: 0.78) : Color(red: 0.12, green: 0.16, blue: 0.23))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(sel ? Color.cyan : Color.gray.opacity(0.45), lineWidth: 1))
        }
    }
}

struct VodDetailSheet: View {
    let group: GroupedItem
    let onPlay: (String, StreamItem) -> Void
    @StateObject private var store = PlaybackStore.shared
    @State private var selectedIdx = 0

    var body: some View {
        NavigationStack {
            HStack(spacing: 18) {
                AsyncImage(url: URL(string: group.primary.iconUrl)) { img in
                    img.resizable().scaledToFit()
                } placeholder: { Color.gray.opacity(0.2) }
                .frame(width: 130, height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                VStack(alignment: .leading, spacing: 12) {
                    Text(group.displayTitle)
                        .font(.title3.bold())

                    if group.variants.count > 1 {
                        Picker("Versão", selection: $selectedIdx) {
                            ForEach(Array(group.variants.enumerated()), id: \.offset) { idx, v in
                                Text(v.name).tag(idx)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    HStack(spacing: 10) {
                        Button {
                            let v = group.variants[selectedIdx]
                            let url = "\(store.dnsUrl)/movie/\(store.username)/\(store.password)/\(v.id).\(v.ext.isEmpty ? "mp4" : v.ext)"
                            onPlay(url, v)
                        } label: {
                            Label("Assistir", systemImage: "play.fill")
                                .font(.subheadline.bold())
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(Color.red)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }

                        Button {
                            store.toggleWatchlist(FavoriteItem(id: group.primary.id, name: group.displayTitle, categoryId: group.primary.categoryId, ext: group.primary.ext, iconUrl: group.primary.iconUrl, kind: "vod"))
                        } label: {
                            Text(store.isInWatchlist(id: group.primary.id, kind: "vod") ? "📌 Na Lista" : "📌 Mais Tarde")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(Color.blue.opacity(0.25))
                                .clipShape(Capsule())
                        }
                    }
                    Spacer()
                }
            }
            .padding()
        }
    }
}

struct SeriesDetailSheet: View {
    let series: StreamItem
    let episodes: [EpisodeItem]
    let onPlayEp: (EpisodeItem, Int) -> Void

    var body: some View {
        NavigationStack {
            List(Array(episodes.enumerated()), id: \.element.id) { idx, ep in
                Button {
                    onPlayEp(ep, idx)
                } label: {
                    HStack {
                        Text("T\(ep.season)•E\(ep.episodeNum)")
                            .font(.caption.bold())
                            .foregroundStyle(.cyan)
                        Text(ep.title)
                            .font(.subheadline)
                            .foregroundStyle(.white)
                        Spacer()
                        Image(systemName: "play.circle.fill").foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(series.name)
        }
    }
}

struct LiveSubchannelsSheet: View {
    let group: GroupedItem
    let onSelect: (StreamItem) -> Void

    var body: some View {
        NavigationStack {
            List(group.variants) { ch in
                Button { onSelect(ch) } label: {
                    HStack {
                        Text(ch.name).foregroundStyle(.white)
                        Spacer()
                        Image(systemName: "play.fill").foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(group.displayTitle)
        }
    }
}

struct NoticesSheet: View {
    let notices: [NoticeItem]
    let liveCount: Int
    let vodCount: Int
    let seriesCount: Int
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("🔔 Avisos & Novidades")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Button("Fechar", action: onClose)
                    .font(.caption.bold())
                    .foregroundStyle(.cyan)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color(red: 0.06, green: 0.09, blue: 0.16))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.cyan.opacity(0.5), lineWidth: 1))
            }

            Text("📺 \(liveCount) Canais   •   🎬 \(vodCount) Filmes   •   🎞️ \(seriesCount) Séries")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(.cyan)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(Color(red: 0.08, green: 0.11, blue: 0.18))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.cyan.opacity(0.45), lineWidth: 1))

            ScrollView(showsIndicators: false) {
                VStack(spacing: 8) {
                    if notices.isEmpty {
                        Text("Nenhum aviso no momento.")
                            .font(.caption)
                            .foregroundStyle(.gray)
                            .padding(.top, 12)
                    } else {
                        ForEach(notices) { n in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(n.title)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.yellow)
                                Text(n.message)
                                    .font(.caption)
                                    .foregroundStyle(.white)
                                if !n.createdAt.isEmpty {
                                    Text(n.createdAt)
                                        .font(.caption2)
                                        .foregroundStyle(.gray)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Color(red: 0.08, green: 0.11, blue: 0.18))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.yellow.opacity(0.35), lineWidth: 1))
                        }
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: 620, maxHeight: 300)
        .background(
            LinearGradient(
                colors: [Color(red: 0.04, green: 0.07, blue: 0.13), Color(red: 0.08, green: 0.09, blue: 0.17)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.yellow.opacity(0.6), lineWidth: 1.8))
    }
}

struct ReferralSheet: View {
    let info: ReferralInfo?
    var body: some View {
        VStack(spacing: 14) {
            Text("🎁 Indique e Ganhe").font(.title2.bold())
            if let info {
                Text(info.code)
                    .font(.title.bold())
                    .foregroundStyle(.green)
                    .padding()
                    .background(Color.green.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                Text("Indicados: \(info.referredCount) • Bônus: +\(info.bonusDays) dias").foregroundStyle(.gray)
            } else {
                ProgressView("Carregando código...")
            }
            Spacer()
        }.padding(24)
    }
}

struct SpeedtestSheet: View {
    @Binding var isTesting: Bool
    @Binding var resultText: String
    let onRun: () -> Void
    var body: some View {
        VStack(spacing: 16) {
            Text("🚀 Teste de Velocidade").font(.title2.bold())
            if isTesting { ProgressView() }
            Text(resultText).multilineTextAlignment(.center).font(.headline)
            Button("Testar Novamente", action: onRun).buttonStyle(.borderedProminent)
            Spacer()
        }.padding(24)
    }
}

struct RandomPickerSheet: View {
    let vod: [GroupedItem]
    let series: [GroupedItem]
    let onPick: (GroupedItem) -> Void
    var body: some View {
        VStack(spacing: 14) {
            Text("🎲 Surpreenda-me!").font(.title2.bold())
            HStack(spacing: 12) {
                Button("🎬 Sortear Filme") {
                    if let p = vod.randomElement() { onPick(p) }
                }.buttonStyle(.borderedProminent)
                Button("📺 Sortear Série") {
                    if let p = series.randomElement() { onPick(p) }
                }.buttonStyle(.borderedProminent)
            }
            Spacer()
        }.padding(24)
    }
}

struct ProfilesSheet: View {
    let profiles: [CloudProfile]
    let activeId: Int
    let onSelect: (CloudProfile) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("👤 Quem está assistindo?")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Text("🔐 PIN")
                    .font(.caption2.bold())
                    .foregroundStyle(.yellow)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Color(red: 0.06, green: 0.09, blue: 0.16))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.yellow.opacity(0.55), lineWidth: 1))
                Button("Fechar", action: onClose)
                    .font(.caption.bold())
                    .foregroundStyle(.cyan)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color(red: 0.06, green: 0.09, blue: 0.16))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.cyan.opacity(0.5), lineWidth: 1))
            }

            Text("Perfis, Favoritos e Continue de Onde Parou sincronizados entre Celular e Smart TV.")
                .font(.caption2)
                .foregroundStyle(.gray)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(profiles) { p in
                        let isSel = (p.id == activeId || (activeId == 0 && p.isDefault))
                        Button { onSelect(p) } label: {
                            VStack(spacing: 6) {
                                Image(p.isKids ? "joca_kids_world" : "joca_mascote")
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 68, height: 68)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                Text(p.name)
                                    .font(.caption.bold())
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(isSel ? "• Ativo" : (p.isKids ? "Modo Kids" : "Tocar p/ entrar"))
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(isSel ? Color.purple : Color.gray)
                            }
                            .frame(width: 112)
                            .padding(.vertical, 10)
                            .background(isSel ? Color.purple.opacity(0.22) : Color(red: 0.06, green: 0.09, blue: 0.16))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(isSel ? Color.purple : Color.white.opacity(0.18), lineWidth: isSel ? 2 : 1)
                            )
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(18)
        .frame(maxWidth: 620)
        .background(
            LinearGradient(
                colors: [Color(red: 0.04, green: 0.07, blue: 0.13), Color(red: 0.08, green: 0.09, blue: 0.17)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.purple.opacity(0.65), lineWidth: 1.8))
    }
}
