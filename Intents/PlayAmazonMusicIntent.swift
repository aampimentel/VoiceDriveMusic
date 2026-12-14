import AppIntents
import Foundation

/// Lógica testável do intent: resolve o destino e registra o histórico (fonte `.siri`).
@MainActor
struct IntentCommandHandler {
    let repository: ShortcutRepositoryProtocol
    let region: AmazonMusicRegion
    let now: () -> Date

    init(repository: ShortcutRepositoryProtocol, region: AmazonMusicRegion, now: @escaping () -> Date = { Date() }) {
        self.repository = repository
        self.region = region
        self.now = now
    }

    static func live() -> IntentCommandHandler {
        IntentCommandHandler(
            repository: ShortcutRepository(container: SharedModelContainer.shared),
            region: RegionStore().region
        )
    }

    /// Prioridade: entidade de atalho escolhida pela Siri → texto livre (matcher → busca).
    func resolve(request: String?, shortcutID: UUID?) throws -> BridgeResolution {
        if let shortcutID, let shortcut = try repository.shortcut(id: shortcutID) {
            let resolution = BridgeResolution.shortcut(id: shortcut.id, url: shortcut.canonicalURL)
            try persist(rawTranscript: shortcut.voiceAlias, resolution: resolution)
            return resolution
        }

        let rawText = request ?? ""
        let candidates = try repository.allShortcuts().map(\.candidate)
        let resolution = try AmazonMusicBridge(region: region).resolve(rawText, shortcuts: candidates)
        try persist(rawTranscript: rawText, resolution: resolution)
        return resolution
    }

    private func persist(rawTranscript: String, resolution: BridgeResolution) throws {
        let date = now()
        try repository.recordCommand(
            rawTranscript: rawTranscript,
            resolvedURL: resolution.url,
            matchedShortcutID: resolution.shortcutID,
            source: .siri,
            at: date
        )
        if let shortcutID = resolution.shortcutID {
            try repository.markPlayed(shortcutID: shortcutID, at: date)
        }
    }
}

/// Intent principal acionado pela Siri. Não abre a UI do VoiceDrive: devolve um intent de abertura de URL
/// para que o iOS entregue o Universal Link diretamente ao Amazon Music.
struct PlayAmazonMusicIntent: AppIntent {
    static let title: LocalizedStringResource = "Tocar no Amazon Music"
    static let description = IntentDescription("Abre uma playlist salva ou faz uma busca no Amazon Music.")
    static let openAppWhenRun: Bool = false

    /// Ponto de injeção para testes unitários determinísticos em memória.
    @MainActor
    static var makeHandler: @MainActor () -> IntentCommandHandler = {
        IntentCommandHandler.live()
    }

    @Parameter(title: "Atalho de voz")
    var shortcut: ShortcutAppEntity?

    @Parameter(title: "O que tocar")
    var request: String?

    init() {}

    init(request: String?, shortcut: ShortcutAppEntity? = nil) {
        self.request = request
        self.shortcut = shortcut
    }

    /// Resolve o destino e persiste o comando no histórico antes do handoff de URL.
    @MainActor
    func resolveDestination() throws -> BridgeResolution {
        let trimmedRequest = request?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if shortcut == nil && trimmedRequest.isEmpty {
            throw $request.needsValueError("O que você quer ouvir?")
        }

        do {
            return try Self.makeHandler().resolve(request: request, shortcutID: shortcut?.id)
        } catch BridgeError.emptyCommand {
            throw $request.needsValueError("Não entendi. O que você quer ouvir?")
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & OpensIntent {
        let resolution = try resolveDestination()
        return .result(opensIntent: OpenAmazonMusicURLIntent(url: resolution.url))
    }
}
