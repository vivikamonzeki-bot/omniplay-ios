import Foundation

struct CategoryItem: Identifiable, Hashable, Codable {
    let id: String
    let name: String
}

struct StreamItem: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let categoryId: String
    let ext: String
    let iconUrl: String
    let kind: String // "live", "vod", "series"
    let num: String
}

struct GroupedItem: Identifiable, Hashable {
    var id: String { "\(kind)_\(primary.id)_\(displayTitle)" }
    let displayTitle: String
    let primary: StreamItem
    let variants: [StreamItem]
    let kind: String
}

struct CloudProfile: Identifiable, Codable, Hashable {
    let id: Int
    let name: String
    let avatar: String
    let isKids: Bool
    let isDefault: Bool
}

struct ContinueItem: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let kind: String // "vod" or "series"
    let iconUrl: String
    let streamUrl: String
    let positionSec: Double
    let durationSec: Double
    let seriesName: String
    let updatedAt: TimeInterval
}

struct FavoriteItem: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let categoryId: String
    let ext: String
    let iconUrl: String
    let kind: String
}

struct GameMatchItem: Identifiable, Hashable {
    let id: String
    let league: String
    let leagueLogo: String
    let teamHome: String
    let homeLogo: String
    let teamAway: String
    let awayLogo: String
    let scoreHome: String
    let scoreAway: String
    let status: String       // "live", "pre", "post"
    let statusLabel: String  // "Ao vivo • 83'", "Em breve", "Encerrado"
    let timeLabel: String    // "12/12 12:30"
    let channelHint: String
}

struct EpisodeItem: Identifiable, Hashable {
    let id: String
    let title: String
    let season: String
    let episodeNum: String
    let ext: String
    let iconUrl: String
}

struct NoticeItem: Identifiable, Codable, Hashable {
    let id: Int
    let title: String
    let message: String
    let type: String
    let createdAt: String
}

struct ReferralInfo: Codable {
    let ok: Bool
    let code: String
    let bonusDays: Int
    let referredCount: Int
    let redeemedCode: String
}

struct PlayerLaunchPayload: Identifiable {
    let id = UUID()
    let title: String
    let streamId: String
    let kind: String
    let iconUrl: String
    let url: String
    let fallbackUrl: String
    let isLive: Bool
    let resumeSec: Double
    let seriesName: String
    let variants: [StreamItem]
    let episodes: [EpisodeItem]
    let episodeIndex: Int
}

