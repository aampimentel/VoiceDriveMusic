import Foundation

/// Qualificador opcional extraído do comando ("minha playlist", "álbum", "artista").
enum QueryHint: String, Codable, Sendable, CaseIterable {
    case none
    case playlist
    case album
    case artist
}

/// Origem de um comando executado (persistida em `RecentCommand`).
enum CommandSource: String, Codable, Sendable, CaseIterable {
    case siri
    case drivingMode
    case shortcutGrid
    case simulation

    var displayName: String {
        switch self {
        case .siri: return "Siri"
        case .drivingMode: return "Voz"
        case .shortcutGrid: return "Atalho"
        case .simulation: return "Simulação"
        }
    }
}

/// Comando de voz normalizado.
struct ParsedCommand: Equatable, Sendable {
    /// Texto bruto recebido (Siri ou transcrição).
    let rawInput: String
    /// Termo de busca limpo, preservando maiúsculas e acentos (usado na URL de busca).
    let query: String
    /// Termo minúsculo e sem acentos (usado no matching de atalhos).
    let normalizedQuery: String
    let hint: QueryHint

    var isEmpty: Bool { normalizedQuery.isEmpty }
}

/// Resultado da normalização de um texto bruto.
enum ParseOutcome: Equatable, Sendable {
    case command(ParsedCommand)
    case empty
}

/// Representação leve e testável de um atalho salvo (desacoplada do SwiftData).
struct ShortcutCandidate: Equatable, Sendable, Identifiable {
    let id: UUID
    let title: String
    /// Apelido principal primeiro, seguido dos alternativos.
    let aliases: [String]
    let url: URL
    let kind: ShortcutKind
    let lastPlayedAt: Date?

    init(
        id: UUID = UUID(),
        title: String,
        aliases: [String],
        url: URL,
        kind: ShortcutKind = .other,
        lastPlayedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.aliases = aliases
        self.url = url
        self.kind = kind
        self.lastPlayedAt = lastPlayedAt
    }

    var primaryAlias: String { aliases.first ?? title }
}

/// Destino resolvido pelo `AmazonMusicBridge`.
enum BridgeResolution: Equatable, Sendable {
    case shortcut(id: UUID, url: URL)
    case search(query: String, url: URL)

    var url: URL {
        switch self {
        case .shortcut(_, let url): return url
        case .search(_, let url): return url
        }
    }

    var shortcutID: UUID? {
        if case .shortcut(let id, _) = self { return id }
        return nil
    }
}

enum BridgeError: Error, Equatable, LocalizedError {
    case emptyCommand
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .emptyCommand:
            return "Não entendi o pedido. Tente algo como \"tocar treino pesado\"."
        case .invalidURL:
            return "Não foi possível montar o link do Amazon Music."
        }
    }
}
