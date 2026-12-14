import Foundation
import SwiftData

/// Histórico de comandos executados (Siri, voz no Modo Direção, grade de atalhos ou simulação).
@Model
final class RecentCommand {
    @Attribute(.unique) var id: UUID
    var rawTranscript: String
    var resolvedURL: URL?
    var matchedShortcutID: UUID?
    var executedAt: Date
    var sourceRawValue: String

    init(
        id: UUID = UUID(),
        rawTranscript: String,
        resolvedURL: URL?,
        matchedShortcutID: UUID?,
        executedAt: Date = Date(),
        source: CommandSource
    ) {
        self.id = id
        self.rawTranscript = rawTranscript
        self.resolvedURL = resolvedURL
        self.matchedShortcutID = matchedShortcutID
        self.executedAt = executedAt
        self.sourceRawValue = source.rawValue
    }

    var source: CommandSource { CommandSource(rawValue: sourceRawValue) ?? .drivingMode }
}
