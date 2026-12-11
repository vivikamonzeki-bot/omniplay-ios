import SwiftUI

struct HomeView: View {
    @StateObject private var store = PlaybackStore.shared

    @State private var liveCategories: [CategoryItem] = []
    @State private var vodCategories: [CategoryItem] = []
    @State private var seriesCategories: [CategoryItem] = []
    @State private var liveItems: [StreamItem] = []
    @State private var vodItems: [StreamItem] = []
    @State private var seriesItems: [StreamItem] = []
    @State private var gamesMatches: [GameMatchItem] = []
    @State private var profiles: [CloudProfile] = []
    @State private var notices: [NoticeItem] = []
    @State private var isLoadingCatalog = true

    @State private var searchText = ""
    @State private var selectedTab = 0
    @State private var playerPayload: PlayerLaunchPayload?

    // Detail & Modal states
    @State private var selectedVodGroup: GroupedItem?
    @State private var selectedSeriesItem: StreamItem?
    @State private var seriesEpisodes: [EpisodeItem] = []
    @State private var selectedLiveGroup: GroupedItem?
    @State private var showProfilesSheet = false
    @State private var showNoticesSheet = false
    @State private var showReferralSheet = false
    @State private var showSpeedtestSheet = false
    @State private var showRandomSheet = false
    @State private var showPinPrompt = false
    @State private var pinInput = ""
    @State private var speedResultText = ""
    @State private var isTestingSpeed = false
    @State private var referralInfo: ReferralInfo?

    var isKids: Bool { store.activeProfile.isKids }

    var body: some View {
        TabView(selection: $selectedTab) {
            homeTab
                .tabItem { Label("Início", systemImage: "house.fill") }
                .tag(0)

            liveTab
                .tabItem { Label("Ao Vivo", systemImage: "tv.fill") }
                .tag(1)

            gamesTab
                .tabItem { Label("Jogos", systemImage: "sportscourt.fill") }
                .tag(2)

            vodSeriesTab
                .tabItem { Label("Catálogo", systemImage: "film.fill") }
                .tag(3)

            settingsTab
                .tabItem { Label("Mais", systemImage: "gearshape.fill") }
                .tag(4)
        }
        .tint(.red)
        .task {
            await loadAllData()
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
        .sheet(isPresented: $showNoticesSheet) {
            NoticesSheet(notices: notices)
        }
        .sheet(isPresented: $showReferralSheet) {
            ReferralSheet(info: referralInfo)
        }
        .sheet(isPresented: $showSpeedtestSheet) {
            SpeedtestSheet(isTesting: $isTestingSpeed, resultText: $speedResultText) {
                runSpeedtestNow()
            }
        }
        .sheet(isPresented: $showRandomSheet) {
            RandomPickerSheet(vod: groupedVod, series: groupedSeries) { picked in
                showRandomSheet = false
                if picked.kind == "vod" {
                    selectedVodGroup = picked
                } else {
                    openSeries(picked.primary)
                }
            }
        }
        .sheet(isPresented: $showProfilesSheet) {
            ProfilesSheet(profiles: profiles) { prof in
                store.setActiveProfile(prof)
                showProfilesSheet = false
            }
        }
    }

    // MARK: - Tab 0: Início
    private var homeTab: some View {
        NavigationStack {
            ZStack {
                backdropView
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        headerBar
                        heroCard

                        if !store.continueList.isEmpty {
                            sectionTitle("Continue de Onde Parou")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(store.continueList) { c in
                                        Button {
                                            playerPayload = PlayerLaunchPayload(
                                                title: c.kind == "series" && !c.seriesName.isEmpty ? c.seriesName : c.title,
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
                                        } label: {
                                            PosterCard(
                                                title: c.kind == "series" && !c.seriesName.isEmpty ? c.seriesName : c.title,
                                                iconUrl: c.iconUrl,
                                                badge: "\(Int(c.positionSec / 60))m"
                                            )
                                        }
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }

                        if !groupedLive.isEmpty {
                            sectionTitle("Canais Ao Vivo em Destaque")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(groupedLive.prefix(20)) { g in
                                        Button { openLiveGroup(g) } label: {
                                            LiveCard(
                                                title: g.displayTitle,
                                                iconUrl: g.primary.iconUrl,
                                                signals: g.variants.count,
                                                isPinned: store.isPinned(g.primary.id)
                                            )
                                        }
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }

                        if !groupedVod.isEmpty {
                            sectionTitle("Filmes 4K & Lançamentos")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(groupedVod.prefix(20)) { g in
                                        Button { selectedVodGroup = g } label: {
                                            PosterCard(title: g.displayTitle, iconUrl: g.primary.iconUrl, badge: g.variants.count > 1 ? "\(g.variants.count)v" : nil)
                                        }
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }
                    }
                    .padding(.bottom, 30)
                }
            }
            .navigationBarHidden(true)
        }
    }

    // MARK: - Tab 1: Ao Vivo
    private var liveTab: some View {
        NavigationStack {
            ZStack {
                backdropView
                List {
                    ForEach(filteredLive) { g in
                        Button {
                            openLiveGroup(g)
                        } label: {
                            HStack(spacing: 12) {
                                AsyncImage(url: URL(string: g.primary.iconUrl)) { img in
                                    img.resizable().scaledToFit()
                                } placeholder: {
                                    Image(systemName: "tv").foregroundStyle(.cyan)
                                }
                                .frame(width: 48, height: 34)
                                .background(Color.white.opacity(0.06))
                                .clipShape(RoundedRectangle(cornerRadius: 8))

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        if store.isPinned(g.primary.id) {
                                            Text("📌").font(.caption)
                                        }
                                        Text(g.displayTitle)
                                            .font(.subheadline.bold())
                                            .foregroundStyle(.white)
                                    }
                                    Text(g.variants.count > 1 ? "\(g.variants.count) canais/sinais" : "Ao Vivo")
                                        .font(.caption)
                                        .foregroundStyle(.gray)
                                }
                                Spacer()
                                Image(systemName: "play.circle.fill")
                                    .foregroundStyle(.red)
                                    .font(.title3)
                            }
                        }
                        .listRowBackground(Color.white.opacity(0.05))
                        .contextMenu {
                            Button(store.isPinned(g.primary.id) ? "Desafixar do Topo" : "Fixar no Topo (Top 5)") {
                                _ = store.togglePinChannel(g.primary.id)
                            }
                            Button(store.isFavorite(id: g.primary.id, kind: "live") ? "Remover Favorito" : "Favoritar") {
                                store.toggleFavorite(FavoriteItem(id: g.primary.id, name: g.displayTitle, categoryId: g.primary.categoryId, ext: g.primary.ext, iconUrl: g.primary.iconUrl, kind: "live"))
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .searchable(text: $searchText, prompt: "Buscar canal...")
            }
            .navigationTitle("TV Ao Vivo")
        }
    }

    // MARK: - Tab 2: Jogos de Hoje
    private var gamesTab: some View {
        NavigationStack {
            ZStack {
                Image("joca_stadium_freekick")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(Color.black.opacity(0.65))

                ScrollView {
                    VStack(spacing: 12) {
                        if gamesMatches.isEmpty {
                            Text("Nenhum jogo carregado no momento.")
                                .foregroundStyle(.gray)
                                .padding(.top, 60)
                        } else {
                            ForEach(gamesMatches) { m in
                                Button {
                                    playSportsMatch(m)
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text(m.league)
                                                .font(.caption.bold())
                                                .foregroundStyle(.green)
                                            Spacer()
                                            Text(m.timeLabel)
                                                .font(.caption.bold())
                                                .foregroundStyle(.cyan)
                                        }
                                        HStack {
                                            Text(m.teamHome)
                                                .font(.subheadline.bold())
                                                .foregroundStyle(.white)
                                                .frame(maxWidth: .infinity, alignment: .trailing)
                                            Text("\(m.scoreHome.isEmpty ? "-" : m.scoreHome) x \(m.scoreAway.isEmpty ? "-" : m.scoreAway)")
                                                .font(.headline.bold())
                                                .foregroundStyle(.yellow)
                                                .padding(.horizontal, 10)
                                            Text(m.teamAway)
                                                .font(.subheadline.bold())
                                                .foregroundStyle(.white)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                        }
                                    }
                                    .padding(14)
                                    .background(Color.black.opacity(0.7))
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.green.opacity(0.45), lineWidth: 1))
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Jogos de Hoje")
        }
    }

    // MARK: - Tab 3: Catálogo (Filmes, Séries, Favoritos, Mais Tarde)
    private var vodSeriesTab: some View {
        NavigationStack {
            ZStack {
                backdropView
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if !store.watchlist.isEmpty {
                            sectionTitle("📌 Assistir Mais Tarde")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(store.watchlist) { w in
                                        Button {
                                            let st = StreamItem(id: w.id, name: w.name, categoryId: w.categoryId, ext: w.ext, iconUrl: w.iconUrl, kind: w.kind, num: "")
                                            if w.kind == "vod" {
                                                selectedVodGroup = GroupedItem(displayTitle: w.name, primary: st, variants: [st], kind: "vod")
                                            } else {
                                                openSeries(st)
                                            }
                                        } label: {
                                            PosterCard(title: w.name, iconUrl: w.iconUrl, badge: "📌")
                                        }
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }

                        sectionTitle("🎬 Filmes (\(vodItems.count))")
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 12)], spacing: 14) {
                            ForEach(filteredVod.prefix(60)) { g in
                                Button { selectedVodGroup = g } label: {
                                    PosterCard(title: g.displayTitle, iconUrl: g.primary.iconUrl, badge: g.variants.count > 1 ? "\(g.variants.count)v" : nil)
                                }
                            }
                        }
                        .padding(.horizontal, 16)

                        sectionTitle("🎞️ Séries (\(seriesItems.count))")
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 12)], spacing: 14) {
                            ForEach(filteredSeries.prefix(60)) { g in
                                Button { openSeries(g.primary) } label: {
                                    PosterCard(title: g.displayTitle, iconUrl: g.primary.iconUrl, badge: nil)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.vertical, 16)
                }
                .searchable(text: $searchText, prompt: "Buscar filmes ou séries...")
            }
            .navigationTitle("Filmes & Séries")
        }
    }

    // MARK: - Tab 4: Mais & Configurações
    private var settingsTab: some View {
        NavigationStack {
            ZStack {
                backdropView
                List {
                    Section("Resumo do Catálogo") {
                        HStack {
                            Text("📺 \(liveItems.count) Canais")
                            Spacer()
                            Text("🎬 \(vodItems.count) Filmes")
                            Spacer()
                            Text("🎞️ \(seriesItems.count) Séries")
                        }
                        .font(.caption.bold())
                        .foregroundStyle(.cyan)
                    }

                    Section("Conta & Perfis") {
                        Button("👤 Perfil: \(store.activeProfile.name)\(isKids ? " (Kids)" : "")") {
                            showProfilesSheet = true
                        }
                        if !store.vencimento.isEmpty {
                            Text("📅 Vencimento: \(store.vencimento)")
                        }
                        if let url = URL(string: store.renewUrl), !store.renewUrl.isEmpty {
                            Link("💳 Renovar Assinatura via PIX", destination: url)
                                .foregroundStyle(.green)
                        }
                        Button("🎁 Indique e Ganhe (+3 dias bônus)") {
                            showReferralSheet = true
                            Task { referralInfo = await ApiService.shared.fetchReferral(username: store.username) }
                        }
                    }

                    Section("Ferramentas & Economia") {
                        Toggle("📶 Economia de Dados no 4G/5G", isOn: Binding(
                            get: { store.dataSaver4G },
                            set: { store.setDataSaver($0) }
                        ))
                        Button("🚀 Teste de Velocidade (Mbps)") {
                            showSpeedtestSheet = true
                            runSpeedtestNow()
                        }
                        Button("🔔 Avisos do Sistema (\(notices.count))") {
                            showNoticesSheet = true
                        }
                        Button("🎲 Surpreenda-me (Sorteio do Joca)") {
                            showRandomSheet = true
                        }
                    }

                    Section {
                        Button("Sair da Conta", role: .destructive) {
                            store.logout()
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Configurações")
        }
    }

    // MARK: - Helpers & UI Components
    private var backdropView: some View {
        Group {
            if isKids {
                Image("joca_kids_world")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(Color.black.opacity(0.45))
            } else {
                Image("hero_bg")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.78))
            }
        }
    }

    private var headerBar: some View {
        HStack {
            Text("OmniPlay")
                .font(.title2.weight(.black))
                .foregroundStyle(.white)
            Text("TV")
                .font(.caption.bold())
                .foregroundStyle(.red)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.red.opacity(0.2))
                .clipShape(Capsule())
            Spacer()
            Button { showNoticesSheet = true } label: {
                Image(systemName: "bell.fill")
                    .foregroundStyle(.yellow)
                    .padding(8)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Circle())
            }
            Button { showProfilesSheet = true } label: {
                Text(isKids ? "🧸 Kids" : "👤 \(store.activeProfile.name)")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.purple.opacity(0.28))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    private var heroCard: some View {
        ZStack(alignment: .bottomLeading) {
            if !isKids {
                HStack {
                    Spacer()
                    Image("joca_mascote")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 150)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(isKids ? "🌈 Mundo Kids do Joca" : "Canais Ao Vivo, Filmes 4K & Séries")
                    .font(.headline.bold())
                    .foregroundStyle(.white)
                HStack(spacing: 10) {
                    Button("🎲 Surpreenda-me") {
                        showRandomSheet = true
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.purple)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())

                    Button("📺 Ao Vivo") {
                        selectedTab = 1
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.red)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                }
            }
            .padding(16)
        }
        .frame(height: 156)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.cyan.opacity(0.35), lineWidth: 1))
        .padding(.horizontal, 16)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.headline.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
    }

    private var groupedLive: [GroupedItem] {
        let pinned = Set(store.pinnedChannels)
        var map: [String: [StreamItem]] = [:]
        var order: [String] = []
        for item in liveItems {
            let clean = normalizeLive(item.name)
            let key = clean.lowercased()
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(item)
        }
        let grouped = order.compactMap { key -> GroupedItem? in
            guard let list = map[key], let first = list.first else { return nil }
            return GroupedItem(displayTitle: normalizeLive(first.name), primary: first, variants: list, kind: "live")
        }
        return grouped.sorted { a, b in
            let aPin = pinned.contains(a.primary.id)
            let bPin = pinned.contains(b.primary.id)
            if aPin != bPin { return aPin }
            return false
        }
    }

    private var groupedVod: [GroupedItem] {
        var map: [String: [StreamItem]] = [:]
        var order: [String] = []
        for item in vodItems {
            let clean = normalizeVod(item.name)
            let key = clean.lowercased()
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(item)
        }
        return order.compactMap { key -> GroupedItem? in
            guard let list = map[key], let first = list.first else { return nil }
            return GroupedItem(displayTitle: normalizeVod(first.name), primary: first, variants: list, kind: "vod")
        }
    }

    private var groupedSeries: [GroupedItem] {
        seriesItems.map { GroupedItem(displayTitle: $0.name, primary: $0, variants: [$0], kind: "series") }
    }

    private var filteredLive: [GroupedItem] {
        if searchText.isEmpty { return groupedLive }
        return groupedLive.filter { $0.displayTitle.localizedCaseInsensitiveContains(searchText) }
    }

    private var filteredVod: [GroupedItem] {
        if searchText.isEmpty { return groupedVod }
        return groupedVod.filter { $0.displayTitle.localizedCaseInsensitiveContains(searchText) }
    }

    private var filteredSeries: [GroupedItem] {
        if searchText.isEmpty { return groupedSeries }
        return groupedSeries.filter { $0.displayTitle.localizedCaseInsensitiveContains(searchText) }
    }

    private func normalizeLive(_ raw: String) -> String {
        raw.replacingOccurrences(of: "\\b(4K|UHD|FHD|HD|SD|H265|HEVC)\\b", with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private func normalizeVod(_ raw: String) -> String {
        raw.replacingOccurrences(of: "\\b(4K|UHD|HDR|LEG|LEGENDADO)\\b", with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private func openLiveGroup(_ g: GroupedItem) {
        if g.variants.count > 1 {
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

    private func loadAllData() async {
        isLoadingCatalog = true
        let u = store.username
        let p = store.password
        let dns = store.dnsUrl
        async let liveRaw = ApiService.shared.fetchCatalog(action: "get_live_streams", dns: dns, username: u, password: p)
        async let vodRaw = ApiService.shared.fetchCatalog(action: "get_vod_streams", dns: dns, username: u, password: p)
        async let serRaw = ApiService.shared.fetchCatalog(action: "get_series", dns: dns, username: u, password: p)
        async let gamesRaw = ApiService.shared.fetchGamesToday()
        async let profRaw = ApiService.shared.fetchProfiles(username: u)
        async let notRaw = ApiService.shared.fetchNotices()

        let (l, v, s, g, pr, no) = await (liveRaw, vodRaw, serRaw, gamesRaw, profRaw, notRaw)
        liveItems = l.map { StreamItem(id: "\($0["stream_id"] ?? "")", name: ($0["name"] as? String) ?? "", categoryId: "\($0["category_id"] ?? "")", ext: "m3u8", iconUrl: ($0["stream_icon"] as? String) ?? "", kind: "live", num: "\($0["num"] ?? "")") }
        vodItems = v.map { StreamItem(id: "\($0["stream_id"] ?? "")", name: ($0["name"] as? String) ?? "", categoryId: "\($0["category_id"] ?? "")", ext: ($0["container_extension"] as? String) ?? "mp4", iconUrl: ($0["stream_icon"] as? String) ?? "", kind: "vod", num: "") }
        seriesItems = s.map { StreamItem(id: "\($0["series_id"] ?? "")", name: ($0["name"] as? String) ?? "", categoryId: "\($0["category_id"] ?? "")", ext: "mp4", iconUrl: ($0["cover"] as? String) ?? "", kind: "series", num: "") }
        gamesMatches = g
        profiles = pr
        notices = no
        isLoadingCatalog = false
    }
}

// MARK: - Cards & Sheets
struct PosterCard: View {
    let title: String
    let iconUrl: String
    let badge: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                AsyncImage(url: URL(string: iconUrl)) { img in
                    img.resizable().scaledToFill()
                } placeholder: {
                    Color.white.opacity(0.08)
                }
                .frame(width: 112, height: 162)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                if let badge {
                    Text(badge)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.red)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .padding(6)
                }
            }
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .lineLimit(2)
                .frame(width: 112, alignment: .leading)
        }
    }
}

struct LiveCard: View {
    let title: String
    let iconUrl: String
    let signals: Int
    let isPinned: Bool

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                AsyncImage(url: URL(string: iconUrl)) { img in
                    img.resizable().scaledToFit()
                } placeholder: {
                    Image(systemName: "tv").foregroundStyle(.cyan)
                }
                .padding(10)
                .frame(width: 140, height: 82)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                if isPinned || signals > 1 {
                    Text(isPinned ? "📌" : "\(signals) sinais")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.red)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .padding(5)
                }
            }
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(width: 140)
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
            VStack(spacing: 16) {
                AsyncImage(url: URL(string: group.primary.iconUrl)) { img in
                    img.resizable().scaledToFit()
                } placeholder: { Color.gray.opacity(0.2) }
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                Text(group.displayTitle)
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)

                if group.variants.count > 1 {
                    Picker("Versão", selection: $selectedIdx) {
                        ForEach(Array(group.variants.enumerated()), id: \.offset) { idx, v in
                            Text(v.name).tag(idx)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                HStack(spacing: 12) {
                    Button {
                        let v = group.variants[selectedIdx]
                        let url = "\(store.dnsUrl)/movie/\(store.username)/\(store.password)/\(v.id).\(v.ext.isEmpty ? "mp4" : v.ext)"
                        onPlay(url, v)
                    } label: {
                        Label("Assistir", systemImage: "play.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.red)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }

                    Button {
                        store.toggleWatchlist(FavoriteItem(id: group.primary.id, name: group.displayTitle, categoryId: group.primary.categoryId, ext: group.primary.ext, iconUrl: group.primary.iconUrl, kind: "vod"))
                    } label: {
                        Text(store.isInWatchlist(id: group.primary.id, kind: "vod") ? "📌 Na Lista" : "📌 Mais Tarde")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(Color.blue.opacity(0.2))
                            .clipShape(Capsule())
                    }
                }
                Spacer()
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
                Button {
                    onSelect(ch)
                } label: {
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
    var body: some View {
        NavigationStack {
            List(notices) { n in
                VStack(alignment: .leading, spacing: 4) {
                    Text(n.title).font(.headline).foregroundStyle(.yellow)
                    Text(n.message).font(.subheadline)
                    Text(n.createdAt).font(.caption2).foregroundStyle(.gray)
                }
            }
            .navigationTitle("🔔 Avisos")
        }
    }
}

struct ReferralSheet: View {
    let info: ReferralInfo?
    var body: some View {
        VStack(spacing: 16) {
            Text("🎁 Indique e Ganhe")
                .font(.title2.bold())
            if let info {
                Text(info.code)
                    .font(.title.bold())
                    .foregroundStyle(.green)
                    .padding()
                    .background(Color.green.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                Text("Indicados: \(info.referredCount) • Bônus: +\(info.bonusDays) dias")
                    .foregroundStyle(.gray)
            } else {
                ProgressView("Carregando código...")
            }
            Spacer()
        }
        .padding(24)
    }
}

struct SpeedtestSheet: View {
    @Binding var isTesting: Bool
    @Binding var resultText: String
    let onRun: () -> Void
    var body: some View {
        VStack(spacing: 18) {
            Text("🚀 Teste de Velocidade")
                .font(.title2.bold())
            if isTesting { ProgressView() }
            Text(resultText)
                .multilineTextAlignment(.center)
                .font(.headline)
            Button("Testar Novamente", action: onRun)
                .buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding(24)
    }
}

struct RandomPickerSheet: View {
    let vod: [GroupedItem]
    let series: [GroupedItem]
    let onPick: (GroupedItem) -> Void
    var body: some View {
        VStack(spacing: 14) {
            Text("🎲 Surpreenda-me!")
                .font(.title2.bold())
            Button("🎬 Sortear Filme") {
                if let p = vod.randomElement() { onPick(p) }
            }.buttonStyle(.borderedProminent)
            Button("📺 Sortear Série") {
                if let p = series.randomElement() { onPick(p) }
            }.buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding(24)
    }
}

struct ProfilesSheet: View {
    let profiles: [CloudProfile]
    let onSelect: (CloudProfile) -> Void
    var body: some View {
        NavigationStack {
            List(profiles) { p in
                Button {
                    onSelect(p)
                } label: {
                    HStack {
                        Text(p.isKids ? "🧸" : "👤")
                        Text(p.name)
                        Spacer()
                        if p.isKids {
                            Text("KIDS").font(.caption.bold()).foregroundStyle(.green)
                        }
                    }
                }
            }
            .navigationTitle("Perfis")
        }
    }
}

