import AppIntents
import Foundation

/// Atalho salvo exposto à Siri ("Tocar treino pesado no VoiceDrive").
struct ShortcutAppEntity: AppEntity, Identifiable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Atalho de voz")
    static let defaultQuery = ShortcutEntityQuery()

    let id: UUID
    let alias: String
    let title: String
    let url: URL

    init(id: UUID, alias: String, title: String, url: URL) {
        self.id = id
        self.alias = alias
        self.title = title
        self.url = url
    }

    init(candidate: ShortcutCandidate) {
        self.init(id: candidate.id, alias: candidate.primaryAlias, title: candidate.title, url: candidate.url)
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(alias)", subtitle: "\(title)")
    }
}

struct ShortcutEntityQuery: EntityStringQuery {
    init() {}

    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [ShortcutAppEntity] {
        let wanted = Set(identifiers)
        return try Self.loadCandidates()
            .filter { wanted.contains($0.id) }
            .map(ShortcutAppEntity.init(candidate:))
    }

    @MainActor
    func entities(matching string: String) async throws -> [ShortcutAppEntity] {
        Self.filter(try Self.loadCandidates(), matching: string).map(ShortcutAppEntity.init(candidate:))
    }

    @MainActor
    func suggestedEntities() async throws -> [ShortcutAppEntity] {
        try Self.loadCandidates().map(ShortcutAppEntity.init(candidate:))
    }

    /// Filtro puro: apelidos/título que contêm o termo, ou o match determinístico do `ShortcutMatcher`.
    static func filter(_ candidates: [ShortcutCandidate], matching string: String) -> [ShortcutCandidate] {
        let term = CommandParser.normalize(string)
        guard !term.isEmpty else { return candidates }

        var result = candidates.filter { candidate in
            (candidate.aliases + [candidate.title]).contains { CommandParser.normalize($0).contains(term) }
        }
        if case .command(let command) = CommandParser().parse(string),
           let match = ShortcutMatcher().match(command, in: candidates),
           !result.contains(where: { $0.id == match.id }) {
            result.insert(match, at: 0)
        }
        return result
    }

    @MainActor
    private static func loadCandidates() throws -> [ShortcutCandidate] {
        try ShortcutRepository(container: SharedModelContainer.shared).allShortcuts().map(\.candidate)
    }
}
