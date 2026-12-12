import Foundation

final class ApiService {
    static let shared = ApiService()
    static let panelBase = "https://auratv.tail118d0e.ts.net"

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 25
        return URLSession(configuration: cfg)
    }()

    func login(username: String, password: String) async throws -> (dns: String, venc: String, renewUrl: String) {
        var comps = URLComponents(string: "\(Self.panelBase)/api_app_login.php")!
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var form = URLComponents()
        form.queryItems = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password),
            URLQueryItem(name: "device", value: "iPhone")
        ]
        req.httpBody = form.percentEncodedQuery?.data(using: .utf8)

        let (data, _) = try await session.data(for: req)
        let obj = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        guard (obj["ok"] as? Bool) == true else {
            let err = (obj["error"] as? String) ?? "Usuário ou senha inválidos."
            throw NSError(domain: "OmniPlay", code: 401, userInfo: [NSLocalizedDescriptionKey: err])
        }
        let dns = (obj["dns"] as? String) ?? (obj["server_url"] as? String) ?? ""
        let venc = (obj["vencimento"] as? String) ?? (obj["exp_date_br"] as? String) ?? ""
        let renew = (obj["renew_url"] as? String) ?? ""
        return (dns, venc, renew)
    }

    func fetchCatalog(action: String, dns: String, username: String, password: String, forceRefresh: Bool = false) async -> [[String: Any]] {
        let cacheUrl = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("omniplay_\(action).json")

        if !forceRefresh, let cacheUrl,
           let attrs = try? FileManager.default.attributesOfItem(atPath: cacheUrl.path),
           let modDate = attrs[.modificationDate] as? Date,
           Date().timeIntervalSince(modDate) < 1800,
           let data = try? Data(contentsOf: cacheUrl),
           let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]], !arr.isEmpty {
            return arr
        }

        var comps = URLComponents(string: "\(Self.panelBase)/api_app_catalog.php")!
        comps.queryItems = [
            URLQueryItem(name: "action", value: action),
            URLQueryItem(name: "dns", value: dns),
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password)
        ]
        guard let url = comps.url else { return [] }
        do {
            let (data, _) = try await session.data(from: url)
            if let arr = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                if !arr.isEmpty, let cacheUrl {
                    try? data.write(to: cacheUrl)
                }
                return arr
            }
        } catch {}
        if let cacheUrl, let data = try? Data(contentsOf: cacheUrl),
           let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            return arr
        }
        return []
    }

    func fetchSeriesEpisodes(seriesId: String, dns: String, username: String, password: String) async -> [EpisodeItem] {
        var comps = URLComponents(string: "\(Self.panelBase)/api_app_catalog.php")!
        comps.queryItems = [
            URLQueryItem(name: "action", value: "get_series_info"),
            URLQueryItem(name: "series_id", value: seriesId),
            URLQueryItem(name: "dns", value: dns),
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password)
        ]
        guard let url = comps.url else { return [] }
        do {
            let (data, _) = try await session.data(from: url)
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let epsDict = obj["episodes"] as? [String: [[String: Any]]] else { return [] }
            var out: [EpisodeItem] = []
            let sortedSeasons = epsDict.keys.sorted { (Int($0) ?? 0) < (Int($1) ?? 0) }
            for season in sortedSeasons {
                for ep in epsDict[season] ?? [] {
                    let id = "\(ep["id"] ?? "")"
                    let title = (ep["title"] as? String) ?? "Episódio \(ep["episode_num"] ?? "")"
                    let epNum = "\(ep["episode_num"] ?? "")"
                    let ext = (ep["container_extension"] as? String) ?? "mp4"
                    let info = ep["info"] as? [String: Any]
                    let icon = (info?["movie_image"] as? String) ?? ""
                    out.append(EpisodeItem(id: id, title: title, season: season, episodeNum: epNum, ext: ext, iconUrl: icon))
                }
            }
            return out
        } catch {}
        return []
    }

    func fetchGamesToday() async -> [GameMatchItem] {
        guard let url = URL(string: "\(Self.panelBase)/api_app_jogos.php") else { return [] }
        do {
            let (data, _) = try await session.data(from: url)
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let arr = obj["matches"] as? [[String: Any]] else { return [] }
            return arr.enumerated().map { idx, m in
                let hints = (m["channels_hint"] as? [String]) ?? []
                return GameMatchItem(
                    id: "\(m["id"] ?? idx)",
                    league: (m["league_name"] as? String) ?? (m["league"] as? String) ?? "Futebol",
                    leagueLogo: (m["league_logo"] as? String) ?? "",
                    teamHome: (m["home_name"] as? String) ?? (m["home"] as? String) ?? "",
                    homeLogo: (m["home_logo"] as? String) ?? "",
                    teamAway: (m["away_name"] as? String) ?? (m["away"] as? String) ?? "",
                    awayLogo: (m["away_logo"] as? String) ?? "",
                    scoreHome: "\(m["home_score"] ?? m["score_home"] ?? "0")",
                    scoreAway: "\(m["away_score"] ?? m["score_away"] ?? "0")",
                    status: (m["status"] as? String) ?? "pre",
                    statusLabel: (m["status_label"] as? String) ?? "Em breve",
                    timeLabel: (m["date_label"] as? String) ?? (m["time_label"] as? String) ?? "",
                    channelHint: hints.first ?? (m["channel"] as? String) ?? ""
                )
            }
        } catch {}
        return []
    }

    func fetchProfiles(username: String) async -> [CloudProfile] {
        var comps = URLComponents(string: "\(Self.panelBase)/api_app_profiles.php")!
        comps.queryItems = [
            URLQueryItem(name: "action", value: "list"),
            URLQueryItem(name: "username", value: username)
        ]
        guard let url = comps.url else { return [] }
        do {
            let (data, _) = try await session.data(from: url)
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let arr = obj["profiles"] as? [[String: Any]] else { return [] }
            return arr.map { p in
                CloudProfile(
                    id: (p["id"] as? Int) ?? 0,
                    name: (p["name"] as? String) ?? "Principal",
                    avatar: (p["avatar"] as? String) ?? "joca",
                    isKids: ((p["is_kids"] as? Int) ?? 0) == 1,
                    isDefault: ((p["is_default"] as? Int) ?? 0) == 1
                )
            }
        } catch {}
        return []
    }

    func fetchNotices() async -> [NoticeItem] {
        guard let url = URL(string: "\(Self.panelBase)/api_app_notices.php") else { return [] }
        do {
            let (data, _) = try await session.data(from: url)
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let arr = obj["notices"] as? [[String: Any]] else { return [] }
            return arr.map { n in
                NoticeItem(
                    id: (n["id"] as? Int) ?? 0,
                    title: (n["title"] as? String) ?? "Aviso",
                    message: (n["message"] as? String) ?? "",
                    type: (n["type"] as? String) ?? "info",
                    createdAt: (n["created_at"] as? String) ?? ""
                )
            }
        } catch {}
        return []
    }

    func fetchReferral(username: String) async -> ReferralInfo? {
        var comps = URLComponents(string: "\(Self.panelBase)/api_app_referral.php")!
        comps.queryItems = [
            URLQueryItem(name: "action", value: "info"),
            URLQueryItem(name: "username", value: username)
        ]
        guard let url = comps.url else { return nil }
        do {
            let (data, _) = try await session.data(from: url)
            guard let o = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  (o["ok"] as? Bool) == true else { return nil }
            return ReferralInfo(
                ok: true,
                code: (o["code"] as? String) ?? "",
                bonusDays: (o["bonus_days"] as? Int) ?? 0,
                referredCount: (o["referred_count"] as? Int) ?? 0,
                redeemedCode: (o["redeemed_code"] as? String) ?? ""
            )
        } catch {}
        return nil
    }

    func runSpeedtest() async -> (mbps: Double, pingMs: Int) {
        let pingStart = Date()
        if let pingUrl = URL(string: "\(Self.panelBase)/api_app_speedtest.php?action=ping") {
            _ = try? await session.data(from: pingUrl)
        }
        let pingMs = Int(Date().timeIntervalSince(pingStart) * 1000)

        guard let dlUrl = URL(string: "\(Self.panelBase)/api_app_speedtest.php?mb=2") else {
            return (0, pingMs)
        }
        let dlStart = Date()
        do {
            let (data, _) = try await session.data(from: dlUrl)
            let secs = max(0.05, Date().timeIntervalSince(dlStart))
            let mbps = (Double(data.count) * 8.0) / (secs * 1_000_000.0)
            return (mbps, pingMs)
        } catch {
            return (0, pingMs)
        }
    }
}

