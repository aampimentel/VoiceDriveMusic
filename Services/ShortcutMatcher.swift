import Foundation

/// Resolução determinística de atalhos salvos (SPEC §2.3):
/// 1. match exato; 2. fuzzy (Levenshtein normalizado ≥ 0,80); 3. prefixo inequívoco; senão `nil`.
struct ShortcutMatcher: Sendable {
    static let fuzzyThreshold = 0.80
    /// Tamanho mínimo da consulta para aceitar match por prefixo.
    static let minimumPrefixLength = 4
    /// Tolerância de ponto flutuante (ex.: 1 - 1/5 deve contar como 0,80).
    private static let epsilon = 1e-9

    init() {}

    func match(_ command: ParsedCommand, in candidates: [ShortcutCandidate]) -> ShortcutCandidate? {
        let query = command.normalizedQuery
        guard !query.isEmpty else { return nil }

        // 1. Match exato (case/accent-insensitive).
        let exact = candidates.filter { candidate in
            candidate.aliases.contains { CommandParser.normalize($0) == query }
        }
        if !exact.isEmpty { return Self.mostRecent(exact) }

        // 2. Match aproximado.
        let scored: [(candidate: ShortcutCandidate, score: Double)] = candidates.compactMap { candidate in
            let best = candidate.aliases
                .map { Self.similarity(query, CommandParser.normalize($0)) }
                .max() ?? 0
            return best + Self.epsilon >= Self.fuzzyThreshold ? (candidate, best) : nil
        }
        if let topScore = scored.map(\.score).max() {
            let top = scored.filter { abs($0.score - topScore) < Self.epsilon }.map(\.candidate)
            return Self.mostRecent(top)
        }

        // 3. Prefixo inequívoco em fronteira de palavra ("treino" → "treino pesado").
        guard query.count >= Self.minimumPrefixLength else { return nil }
        let prefixed = candidates.filter { candidate in
            candidate.aliases.contains { CommandParser.normalize($0).hasPrefix(query + " ") }
        }
        return prefixed.count == 1 ? prefixed[0] : nil
    }

    /// Desempate determinístico: `lastPlayedAt` mais recente; depois `id` em ordem lexicográfica.
    static func mostRecent(_ candidates: [ShortcutCandidate]) -> ShortcutCandidate? {
        candidates.sorted { lhs, rhs in
            let left = lhs.lastPlayedAt ?? .distantPast
            let right = rhs.lastPlayedAt ?? .distantPast
            if left != right { return left > right }
            return lhs.id.uuidString < rhs.id.uuidString
        }.first
    }

    /// 1 − distância / max(len), em [0, 1].
    static func similarity(_ lhs: String, _ rhs: String) -> Double {
        let maxLength = max(lhs.count, rhs.count)
        guard maxLength > 0 else { return 1 }
        return 1 - Double(levenshtein(lhs, rhs)) / Double(maxLength)
    }

    static func levenshtein(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs)
        let b = Array(rhs)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }

        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            swap(&previous, &current)
        }
        return previous[b.count]
    }
}
