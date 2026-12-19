import AppIntents
import Foundation

/// Resultado da resolução de um comando da Siri com o diálogo falado correspondente.
struct IntentResolution: Equatable, Sendable {
    let destination: BridgeResolution
    let spokenDialog: String
}

/// Lógica testável do intent: resolve o destino, gera o diálogo da Siri e registra o histórico (fonte `.siri`).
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

    /// Diálogo falado pela Siri para confirmação sem olhar a tela (CarPlay / hands-free).
    nonisolated static func spokenDialog(for resolution: BridgeResolution, shortcuts: [ShortcutCandidate]) -> String {
        switch resolution {
        case .shortcut(let id, _):
            let alias = shortcuts.first(where: { $0.id == id })?.primaryAlias ?? "atalho"
            return "Abrindo \(alias) no Amazon Music."
        case .search(let query, _):
            return "Buscando \(query) no Amazon Music."
        }
    }

    /// Prioridade: entidade de atalho escolhida pela Siri → texto livre (matcher → busca).
    func resolve(request: String?, shortcutID: UUID?) throws -> BridgeResolution {
        try resolveWithDialog(request: request, shortcutID: shortcutID).destination
    }

    /// Resolve o destino, persiste o comando no histórico e devolve o diálogo de confirmação da Siri.
    func resolveWithDialog(request: String?, shortcutID: UUID?) throws -> IntentResolution {
        if let shortcutID, let shortcut = try repository.shortcut(id: shortcutID) {
            let resolution = BridgeResolution.shortcut(id: shortcut.id, url: shortcut.canonicalURL)
            try persist(rawTranscript: shortcut.voiceAlias, resolution: resolution)
            let dialog = Self.spokenDialog(for: resolution, shortcuts: [shortcut.candidate])
            return IntentResolution(destination: resolution, spokenDialog: dialog)
        }

        let rawText = request ?? ""
        let candidates = try repository.allShortcuts().map(\.candidate)
        let resolution = try AmazonMusicBridge(region: region).resolve(rawText, shortcuts: candidates)
        try persist(rawTranscript: rawText, resolution: resolution)
        let dialog = Self.spokenDialog(for: resolution, shortcuts: candidates)
        return IntentResolution(destination: resolution, spokenDialog: dialog)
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

/// Intent principal acionado pela Siri. Não abre a UI do VoiceDrive: devolve um diálogo de confirmação
/// e um intent de abertura de URL para que o iOS entregue o Universal Link diretamente ao Amazon Music.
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

    @Parameter(
        title: "O que tocar",
        requestValueDialog: IntentDialog("O que você quer ouvir no Amazon Music?")
    )
    var request: String?

    static var parameterSummary: some ParameterSummary {
        When(\.$shortcut, .hasAnyValue) {
            Summary("Tocar \(\.$shortcut) no Amazon Music")
        } otherwise: {
            Summary("Tocar \(\.$request) no Amazon Music")
        }
    }

    init() {}

    init(request: String?, shortcut: ShortcutAppEntity? = nil) {
        self.request = request
        self.shortcut = shortcut
    }

    /// Resolve o destino e o diálogo da Siri, persistindo o comando no histórico antes do handoff de URL.
    @MainActor
    func resolveIntent() throws -> IntentResolution {
        let trimmedRequest = request?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if shortcut == nil && trimmedRequest.isEmpty {
            throw $request.needsValueError("O que você quer ouvir no Amazon Music?")
        }

        do {
            return try Self.makeHandler().resolveWithDialog(request: request, shortcutID: shortcut?.id)
        } catch BridgeError.emptyCommand {
            throw $request.needsValueError("Não entendi. O que você quer ouvir no Amazon Music?")
        }
    }

    /// Resolve o destino e persiste o comando no histórico antes do handoff de URL.
    @MainActor
    func resolveDestination() throws -> BridgeResolution {
        try resolveIntent().destination
    }

    @MainActor
    func perform() async throws -> some IntentResult & OpensIntent & ProvidesDialog {
        let resolved = try resolveIntent()
        return .result(
            opensIntent: OpenAmazonMusicURLIntent(url: resolved.destination.url),
            dialog: IntentDialog(stringLiteral: resolved.spokenDialog)
        )
    }
}
