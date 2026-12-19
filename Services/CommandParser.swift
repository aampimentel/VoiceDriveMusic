import Foundation

/// Normalização determinística de comandos de voz (SPEC §2.2).
///
/// O texto é processado palavra a palavra: os prefixos são comparados na forma
/// "dobrada" (minúscula, sem acentos), mas o termo de busca devolvido preserva
/// a grafia original para que a URL de busca mantenha acentos e maiúsculas.
struct CommandParser: Sendable {
    /// Verbos de comando, PT-BR e EN.
    static let verbPrefixes: [String] = [
        "quero ouvir",
        "coloca para tocar",
        "coloca pra tocar",
        "tocar",
        "toca",
        "colocar",
        "coloca",
        "ouvir",
        "abrir",
        "abre",
        "play",
        "listen to",
        "open",
    ]

    /// Qualificadores opcionais (já na forma dobrada: "álbum" → "album").
    static let qualifierPrefixes: [(prefix: String, hint: QueryHint)] = [
        ("minha playlist", .playlist),
        ("a playlist", .playlist),
        ("playlist", .playlist),
        ("o album", .album),
        ("album", .album),
        ("o artista", .artist),
        ("artista", .artist),
    ]

    /// Sufixos opcionais do serviço Amazon Music (PT-BR e EN), removidos ao final do comando.
    static let serviceSuffixes: [String] = [
        "no amazon music",
        "na amazon music",
        "pelo amazon music",
        "com amazon music",
        "on amazon music",
        "in amazon music",
        "with amazon music",
        "via amazon music",
    ]

    /// Pontuação removida das extremidades (Siri costuma terminar frases com ".").
    private static let edgePunctuation = CharacterSet(charactersIn: ".,!?;:\"“”«»")

    private static let foldingLocale = Locale(identifier: "pt_BR")

    private static let sortedVerbs: [[String]] = sortByLength(verbPrefixes.map(words))

    private static let sortedServiceSuffixes: [[String]] = sortByLength(serviceSuffixes.map(words))

    private static let sortedQualifiers: [(words: [String], hint: QueryHint)] =
        qualifierPrefixes
            .map { (words: words($0.prefix), hint: $0.hint) }
            .sorted { lhs, rhs in
                if lhs.words.count != rhs.words.count { return lhs.words.count > rhs.words.count }
                return lhs.words.joined(separator: " ").count > rhs.words.joined(separator: " ").count
            }

    init() {}

    /// Minúsculas, sem acentos e com espaços colapsados.
    static func normalize(_ text: String) -> String {
        let folded = text
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: foldingLocale)
            .lowercased()
        return folded.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    func parse(_ rawInput: String) -> ParseOutcome {
        let cleaned = rawInput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: Self.edgePunctuation)
            .precomposedStringWithCanonicalMapping

        var originalWords = cleaned.split(whereSeparator: \.isWhitespace).map(String.init)
        var foldedWords = originalWords.map(Self.normalize)

        if let verb = Self.sortedVerbs.first(where: { Self.hasPrefix(foldedWords, $0) }) {
            originalWords.removeFirst(verb.count)
            foldedWords.removeFirst(verb.count)
        }

        var hint = QueryHint.none
        if let qualifier = Self.sortedQualifiers.first(where: { Self.hasPrefix(foldedWords, $0.words) }) {
            hint = qualifier.hint
            originalWords.removeFirst(qualifier.words.count)
            foldedWords.removeFirst(qualifier.words.count)
        }

        if let suffix = Self.sortedServiceSuffixes.first(where: { Self.hasSuffix(foldedWords, $0) }) {
            originalWords.removeLast(suffix.count)
            foldedWords.removeLast(suffix.count)
        }

        let normalizedQuery = foldedWords.joined(separator: " ")
        guard !normalizedQuery.isEmpty else { return .empty }

        return .command(
            ParsedCommand(
                rawInput: rawInput,
                query: originalWords.joined(separator: " "),
                normalizedQuery: normalizedQuery,
                hint: hint
            )
        )
    }

    // MARK: - Helpers

    private static func words(_ text: String) -> [String] {
        text.split(separator: " ").map(String.init)
    }

    private static func sortByLength(_ list: [[String]]) -> [[String]] {
        list.sorted { lhs, rhs in
            if lhs.count != rhs.count { return lhs.count > rhs.count }
            return lhs.joined(separator: " ").count > rhs.joined(separator: " ").count
        }
    }

    private static func hasPrefix(_ words: [String], _ prefix: [String]) -> Bool {
        guard !prefix.isEmpty, words.count >= prefix.count else { return false }
        return Array(words.prefix(prefix.count)) == prefix
    }

    private static func hasSuffix(_ words: [String], _ suffix: [String]) -> Bool {
        guard !suffix.isEmpty, words.count >= suffix.count else { return false }
        return Array(words.suffix(suffix.count)) == suffix
    }
}
