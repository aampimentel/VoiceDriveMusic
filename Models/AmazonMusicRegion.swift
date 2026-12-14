import Foundation

/// Domínio regional usado para montar Universal Links do Amazon Music.
enum AmazonMusicRegion: String, CaseIterable, Identifiable, Codable, Sendable {
    case br
    case us

    var id: String { rawValue }

    var baseURL: URL {
        switch self {
        case .br:
            return URL(string: "https://music.amazon.com.br")!
        case .us:
            return URL(string: "https://music.amazon.com")!
        }
    }

    var displayName: String {
        switch self {
        case .br:
            return "Brasil (music.amazon.com.br)"
        case .us:
            return "Global (music.amazon.com)"
        }
    }

    /// `.br` quando a região do aparelho é Brasil; `.us` para as demais.
    static func defaultRegion(for locale: Locale = .current) -> AmazonMusicRegion {
        locale.region?.identifier == "BR" ? .br : .us
    }
}

/// Persistência da região escolhida no `UserDefaults` do App Group.
struct RegionStore {
    static let key = "amazonMusicRegion"

    let defaults: UserDefaults
    let locale: Locale

    init(defaults: UserDefaults = AppGroup.userDefaults, locale: Locale = .current) {
        self.defaults = defaults
        self.locale = locale
    }

    var region: AmazonMusicRegion {
        get {
            defaults.string(forKey: Self.key).flatMap(AmazonMusicRegion.init(rawValue:))
                ?? AmazonMusicRegion.defaultRegion(for: locale)
        }
        nonmutating set {
            defaults.set(newValue.rawValue, forKey: Self.key)
        }
    }
}
