import Foundation

@MainActor
final class PlaybackStore: ObservableObject {
    static let shared = PlaybackStore()
    private let defaults = UserDefaults.standard

    @Published var username: String = ""
    @Published var password: String = ""
    @Published var dnsUrl: String = ""
    @Published var vencimento: String = ""
    @Published var renewUrl: String = ""
    @Published var isLoggedIn: Bool = false

    @Published var activeProfile: CloudProfile = CloudProfile(id: 0, name: "Principal", avatar: "joca", isKids: false, isDefault: true)
    @Published var favorites: [FavoriteItem] = []
    @Published var watchlist: [FavoriteItem] = []
    @Published var continueList: [ContinueItem] = []
    @Published var pinnedChannels: [String] = []
    @Published var dataSaver4G: Bool = true
    @Published var preferredVariant: String = ""
    @Published var parentalPin: String = ""

    private init() {
        username = defaults.string(forKey: "username") ?? ""
        password = defaults.string(forKey: "password") ?? ""
        dnsUrl = defaults.string(forKey: "dns_url") ?? ""
        vencimento = defaults.string(forKey: "vencimento") ?? ""
        renewUrl = defaults.string(forKey: "renew_url") ?? ""
        isLoggedIn = !username.isEmpty && !password.isEmpty && !dnsUrl.isEmpty
        dataSaver4G = defaults.object(forKey: "data_saver_4g") as? Bool ?? true
        preferredVariant = defaults.string(forKey: "preferred_variant") ?? ""
        parentalPin = defaults.string(forKey: "parental_pin") ?? ""
        reloadScopedData()
    }

    func saveCredentials(user: String, pass: String, dns: String, venc: String, renew: String) {
        username = user
        password = pass
        dnsUrl = dns
        vencimento = venc
        renewUrl = renew
        defaults.set(user, forKey: "username")
        defaults.set(pass, forKey: "password")
        defaults.set(dns, forKey: "dns_url")
        defaults.set(venc, forKey: "vencimento")
        defaults.set(renew, forKey: "renew_url")
        isLoggedIn = true
        reloadScopedData()
    }

    func logout() {
        defaults.removeObject(forKey: "username")
        defaults.removeObject(forKey: "password")
        defaults.removeObject(forKey: "dns_url")
        username = ""
        password = ""
        dnsUrl = ""
        isLoggedIn = false
    }

    private func scopedKey(_ base: String) -> String {
        if activeProfile.id <= 0 || activeProfile.isDefault { return base }
        return "\(base)_p_\(activeProfile.id)"
    }

    func setActiveProfile(_ profile: CloudProfile) {
        activeProfile = profile
        reloadScopedData()
    }

    func reloadScopedData() {
        if let d = defaults.data(forKey: scopedKey("favorites_json")),
           let arr = try? JSONDecoder().decode([FavoriteItem].self, from: d) {
            favorites = arr
        } else {
            favorites = []
        }

        if let d = defaults.data(forKey: scopedKey("watchlist_json")),
           let arr = try? JSONDecoder().decode([FavoriteItem].self, from: d) {
            watchlist = arr
        } else {
            watchlist = []
        }

        if let d = defaults.data(forKey: scopedKey("continue_json")),
           let arr = try? JSONDecoder().decode([ContinueItem].self, from: d) {
            var seenSeries = Set<String>()
            continueList = arr.filter { item in
                if item.kind == "series" && !item.seriesName.isEmpty {
                    let key = item.seriesName.lowercased().trimmingCharacters(in: .whitespaces)
                    return seenSeries.insert(key).inserted
                }
                return true
            }
        } else {
            continueList = []
        }

        pinnedChannels = defaults.stringArray(forKey: scopedKey("pinned_channels")) ?? []
    }

    func isFavorite(id: String, kind: String) -> Bool {
        favorites.contains { $0.id == id && $0.kind == kind }
    }

    @discardableResult
    func toggleFavorite(_ item: FavoriteItem) -> Bool {
        if let idx = favorites.firstIndex(where: { $0.id == item.id && $0.kind == item.kind }) {
            favorites.remove(at: idx)
            persist(favorites, key: scopedKey("favorites_json"))
            return false
        } else {
            favorites.insert(item, at: 0)
            persist(favorites, key: scopedKey("favorites_json"))
            return true
        }
    }

    func isInWatchlist(id: String, kind: String) -> Bool {
        watchlist.contains { $0.id == id && $0.kind == kind }
    }

    @discardableResult
    func toggleWatchlist(_ item: FavoriteItem) -> Bool {
        if let idx = watchlist.firstIndex(where: { $0.id == item.id && $0.kind == item.kind }) {
            watchlist.remove(at: idx)
            persist(watchlist, key: scopedKey("watchlist_json"))
            return false
        } else {
            watchlist.insert(item, at: 0)
            persist(watchlist, key: scopedKey("watchlist_json"))
            return true
        }
    }

    func isPinned(_ streamId: String) -> Bool {
        pinnedChannels.contains(streamId)
    }

    func togglePinChannel(_ streamId: String) -> Int {
        if let idx = pinnedChannels.firstIndex(of: streamId) {
            pinnedChannels.remove(at: idx)
            defaults.set(pinnedChannels, forKey: scopedKey("pinned_channels"))
            return 0
        }
        if pinnedChannels.count >= 5 { return -1 }
        pinnedChannels.insert(streamId, at: 0)
        defaults.set(pinnedChannels, forKey: scopedKey("pinned_channels"))
        return 1
    }

    func saveProgress(_ item: ContinueItem) {
        guard !item.id.isEmpty, item.positionSec >= 5 else { return }
        continueList.removeAll { $0.id == item.id }
        if item.kind == "series" && !item.seriesName.isEmpty {
            let sKey = item.seriesName.lowercased().trimmingCharacters(in: .whitespaces)
            continueList.removeAll { $0.kind == "series" && $0.seriesName.lowercased().trimmingCharacters(in: .whitespaces) == sKey }
        }
        if item.durationSec > 0 && item.positionSec >= item.durationSec * 0.95 {
            persist(continueList, key: scopedKey("continue_json"))
            return
        }
        continueList.insert(item, at: 0)
        if continueList.count > 30 {
            continueList = Array(continueList.prefix(30))
        }
        persist(continueList, key: scopedKey("continue_json"))
    }

    func setDataSaver(_ enabled: Bool) {
        dataSaver4G = enabled
        defaults.set(enabled, forKey: "data_saver_4g")
    }

    func setPreferredVariant(_ v: String) {
        preferredVariant = v
        defaults.set(v, forKey: "preferred_variant")
    }

    func setParentalPin(_ pin: String) {
        parentalPin = pin.trimmingCharacters(in: .whitespaces)
        defaults.set(parentalPin, forKey: "parental_pin")
    }

    private func persist<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }
}

