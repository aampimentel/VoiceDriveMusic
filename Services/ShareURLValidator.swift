import Foundation

enum ShareURLValidationError: Error, Equatable, LocalizedError {
    case invalidLink

    var errorDescription: String? {
        "Link inválido. Compartilhe um link do Amazon Music (music.amazon.*)."
    }
}

/// Validação e sanitização de links importados (SPEC §2.5).
struct ShareURLValidator: Sendable {
    static let allowedHosts: Set<String> = [
        "music.amazon.com",
        "music.amazon.com.br",
        "music.amazon.co.uk",
        "music.amazon.de",
        "music.amazon.es",
        "music.amazon.fr",
        "music.amazon.it",
        "music.amazon.ca",
        "music.amazon.co.jp",
    ]

    /// Único parâmetro de query preservado; os demais (ref, ref_, do, marketplaceId, musicTerritory...) são descartados.
    static let preservedQueryItems: Set<String> = ["trackAsin"]

    init() {}

    /// Aceita uma URL pura ou um texto que contenha a URL (formato típico do Share Sheet).
    func validate(_ input: String) -> Result<URL, ShareURLValidationError> {
        guard let url = extractURL(from: input) else { return .failure(.invalidLink) }
        return validate(url: url)
    }

    func validate(url: URL) -> Result<URL, ShareURLValidationError> {
        guard
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
            let scheme = components.scheme?.lowercased(),
            scheme == "https" || scheme == "http",
            let host = components.host?.lowercased(),
            Self.allowedHosts.contains(host)
        else {
            return .failure(.invalidLink)
        }

        let path = components.path
        guard !path.isEmpty, path != "/" else { return .failure(.invalidLink) }

        components.scheme = "https"
        components.host = host
        components.port = nil
        components.user = nil
        components.password = nil
        components.fragment = nil
        let kept = (components.queryItems ?? []).filter { Self.preservedQueryItems.contains($0.name) }
        components.queryItems = kept.isEmpty ? nil : kept

        guard let sanitized = components.url else { return .failure(.invalidLink) }
        return .success(sanitized)
    }

    /// Extrai a primeira URL do texto, priorizando links do Amazon Music.
    func extractURL(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if !trimmed.contains(where: \.isWhitespace),
           let direct = URL(string: trimmed),
           direct.scheme != nil,
           direct.host != nil {
            return direct
        }

        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        let urls = detector.matches(in: trimmed, options: [], range: range).compactMap(\.url)
        return urls.first { Self.allowedHosts.contains($0.host?.lowercased() ?? "") } ?? urls.first
    }
}
