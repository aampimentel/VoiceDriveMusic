import Foundation

/// Converte comandos em Universal Links do Amazon Music (SPEC §2.4).
struct AmazonMusicBridge: Sendable {
    /// Caracteres não reservados da RFC 3986 — todo o resto é percent-encoded no segmento de busca.
    static let pathSegmentAllowed = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )

    let region: AmazonMusicRegion
    let parser: CommandParser
    let matcher: ShortcutMatcher

    init(region: AmazonMusicRegion, parser: CommandParser = CommandParser(), matcher: ShortcutMatcher = ShortcutMatcher()) {
        self.region = region
        self.parser = parser
        self.matcher = matcher
    }

    /// Resolve um texto bruto (Siri/transcrição) em um destino.
    func resolve(_ rawInput: String, shortcuts: [ShortcutCandidate]) throws -> BridgeResolution {
        switch parser.parse(rawInput) {
        case .empty:
            throw BridgeError.emptyCommand
        case .command(let command):
            return try resolve(command, shortcuts: shortcuts)
        }
    }

    func resolve(_ command: ParsedCommand, shortcuts: [ShortcutCandidate]) throws -> BridgeResolution {
        guard !command.isEmpty else { throw BridgeError.emptyCommand }
        if let match = matcher.match(command, in: shortcuts) {
            return .shortcut(id: match.id, url: match.url)
        }
        return .search(query: command.query, url: try searchURL(for: command.query))
    }

    /// `https://music.amazon.<tld>/search/<termo-codificado>`
    func searchURL(for query: String) throws -> URL {
        let term = query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping
        guard
            !term.isEmpty,
            let encoded = term.addingPercentEncoding(withAllowedCharacters: Self.pathSegmentAllowed),
            let url = URL(string: region.baseURL.absoluteString + "/search/" + encoded)
        else {
            throw BridgeError.invalidURL
        }
        return url
    }
}
