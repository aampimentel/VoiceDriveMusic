import Foundation
import SwiftData

/// Tipo de destino de um atalho, inferido a partir do path do link do Amazon Music.
enum ShortcutKind: String, Codable, CaseIterable, Sendable {
    case playlist
    case album
    case artist
    case track
    case other

    static func infer(from url: URL) -> ShortcutKind {
        let path = url.path.lowercased()
        if path.contains("/user-playlists/") || path.contains("/playlists/") { return .playlist }
        if path.contains("/albums/") { return .album }
        if path.contains("/artists/") { return .artist }
        if path.contains("/tracks/") { return .track }
        return .other
    }

    var displayName: String {
        switch self {
        case .playlist: return "Playlist"
        case .album: return "Álbum"
        case .artist: return "Artista"
        case .track: return "Faixa"
        case .other: return "Link"
        }
    }

    var systemImage: String {
        switch self {
        case .playlist: return "music.note.list"
        case .album: return "square.stack"
        case .artist: return "music.mic"
        case .track: return "music.note"
        case .other: return "link"
        }
    }
}

/// Atalho de voz salvo pelo usuário (playlist pessoal, álbum, artista...).
@Model
final class VoiceShortcut {
    @Attribute(.unique) var id: UUID
    var title: String
    var voiceAlias: String
    var alternateAliases: [String]
    var canonicalURL: URL
    var kindRawValue: String
    var createdAt: Date
    var lastPlayedAt: Date?

    init(
        id: UUID = UUID(),
        title: String,
        voiceAlias: String,
        alternateAliases: [String] = [],
        canonicalURL: URL,
        kind: ShortcutKind? = nil,
        createdAt: Date = Date(),
        lastPlayedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.voiceAlias = voiceAlias
        self.alternateAliases = alternateAliases
        self.canonicalURL = canonicalURL
        self.kindRawValue = (kind ?? ShortcutKind.infer(from: canonicalURL)).rawValue
        self.createdAt = createdAt
        self.lastPlayedAt = lastPlayedAt
    }

    var kind: ShortcutKind { ShortcutKind(rawValue: kindRawValue) ?? .other }

    var allAliases: [String] { [voiceAlias] + alternateAliases }

    var candidate: ShortcutCandidate {
        ShortcutCandidate(
            id: id,
            title: title,
            aliases: allAliases,
            url: canonicalURL,
            kind: kind,
            lastPlayedAt: lastPlayedAt
        )
    }
}
