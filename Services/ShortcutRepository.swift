import Foundation
import SwiftData

enum ShortcutRepositoryError: Error, Equatable, LocalizedError {
    case emptyAlias
    case duplicateAlias(String)

    var errorDescription: String? {
        switch self {
        case .emptyAlias:
            return "Informe um apelido de voz."
        case .duplicateAlias(let alias):
            return "Já existe um atalho com o apelido \"\(alias)\"."
        }
    }
}

/// Acesso a atalhos e histórico (SwiftData no App Group).
@MainActor
protocol ShortcutRepositoryProtocol: AnyObject {
    func allShortcuts() throws -> [VoiceShortcut]
    func shortcut(id: UUID) throws -> VoiceShortcut?
    @discardableResult
    func addShortcut(title: String, voiceAlias: String, alternateAliases: [String], url: URL) throws -> VoiceShortcut
    func delete(_ shortcut: VoiceShortcut) throws
    func markPlayed(shortcutID: UUID, at date: Date) throws
    @discardableResult
    func recordCommand(
        rawTranscript: String,
        resolvedURL: URL?,
        matchedShortcutID: UUID?,
        source: CommandSource,
        at date: Date
    ) throws -> RecentCommand
    func recentCommands(limit: Int) throws -> [RecentCommand]
}

@MainActor
final class ShortcutRepository: ShortcutRepositoryProtocol {
    static let maxRecentCommands = 50

    let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    convenience init(container: ModelContainer) {
        self.init(context: container.mainContext)
    }

    func allShortcuts() throws -> [VoiceShortcut] {
        let descriptor = FetchDescriptor<VoiceShortcut>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        return try context.fetch(descriptor)
    }

    func shortcut(id: UUID) throws -> VoiceShortcut? {
        let targetID = id
        var descriptor = FetchDescriptor<VoiceShortcut>(predicate: #Predicate { $0.id == targetID })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    @discardableResult
    func addShortcut(title: String, voiceAlias: String, alternateAliases: [String], url: URL) throws -> VoiceShortcut {
        let alias = voiceAlias.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAlias = CommandParser.normalize(alias)
        guard !normalizedAlias.isEmpty else { throw ShortcutRepositoryError.emptyAlias }

        let existingAliases = Set(try allShortcuts().flatMap(\.allAliases).map(CommandParser.normalize))
        guard !existingAliases.contains(normalizedAlias) else {
            throw ShortcutRepositoryError.duplicateAlias(alias)
        }

        var seen: Set<String> = [normalizedAlias]
        let alternates = alternateAliases
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { alternate in
                let normalized = CommandParser.normalize(alternate)
                guard !normalized.isEmpty, !existingAliases.contains(normalized) else { return false }
                return seen.insert(normalized).inserted
            }

        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let shortcut = VoiceShortcut(
            title: cleanTitle.isEmpty ? alias : cleanTitle,
            voiceAlias: alias,
            alternateAliases: alternates,
            canonicalURL: url
        )
        context.insert(shortcut)
        try context.save()
        return shortcut
    }

    func delete(_ shortcut: VoiceShortcut) throws {
        context.delete(shortcut)
        try context.save()
    }

    func markPlayed(shortcutID: UUID, at date: Date) throws {
        guard let shortcut = try shortcut(id: shortcutID) else { return }
        shortcut.lastPlayedAt = date
        try context.save()
    }

    @discardableResult
    func recordCommand(
        rawTranscript: String,
        resolvedURL: URL?,
        matchedShortcutID: UUID?,
        source: CommandSource,
        at date: Date
    ) throws -> RecentCommand {
        let command = RecentCommand(
            rawTranscript: rawTranscript,
            resolvedURL: resolvedURL,
            matchedShortcutID: matchedShortcutID,
            executedAt: date,
            source: source
        )
        context.insert(command)
        try context.save()
        try pruneHistory()
        return command
    }

    func recentCommands(limit: Int) throws -> [RecentCommand] {
        var descriptor = FetchDescriptor<RecentCommand>(sortBy: [SortDescriptor(\.executedAt, order: .reverse)])
        descriptor.fetchLimit = max(0, limit)
        return try context.fetch(descriptor)
    }

    private func pruneHistory() throws {
        let descriptor = FetchDescriptor<RecentCommand>(sortBy: [SortDescriptor(\.executedAt, order: .reverse)])
        let all = try context.fetch(descriptor)
        guard all.count > Self.maxRecentCommands else { return }
        for command in all.dropFirst(Self.maxRecentCommands) {
            context.delete(command)
        }
        try context.save()
    }
}

/// Converte "a, b; c" em ["a", "b", "c"].
enum AliasListParser {
    static func parse(_ text: String) -> [String] {
        text
            .split(whereSeparator: { $0 == "," || $0 == ";" || $0 == "\n" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

/// Criação do `ModelContainer` com fallback (App Group → armazenamento local → memória).
enum ModelContainerFactory {
    static let storeName = "VoiceDrive"
    static let schema = Schema([VoiceShortcut.self, RecentCommand.self])

    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    static func makeShared() -> ModelContainer {
        if isRunningTests, let container = try? makeInMemory() {
            return container
        }
        if AppGroup.containerURL != nil,
           let container = try? ModelContainer(
               for: schema,
               configurations: [
                   ModelConfiguration(
                       storeName,
                       schema: schema,
                       groupContainer: .identifier(AppGroup.identifier),
                       cloudKitDatabase: .none
                   ),
               ]
           ) {
            return container
        }
        if let container = try? ModelContainer(
            for: schema,
            configurations: [
                ModelConfiguration(storeName, schema: schema, groupContainer: .none, cloudKitDatabase: .none),
            ]
        ) {
            return container
        }
        do {
            return try makeInMemory()
        } catch {
            fatalError("Não foi possível criar o ModelContainer: \(error)")
        }
    }

    static func makeInMemory() throws -> ModelContainer {
        try ModelContainer(
            for: schema,
            configurations: [
                ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none),
            ]
        )
    }
}

/// Container único por processo (app + AppIntents no mesmo processo; a extensão tem o seu).
@MainActor
enum SharedModelContainer {
    static let shared: ModelContainer = ModelContainerFactory.makeShared()
}
