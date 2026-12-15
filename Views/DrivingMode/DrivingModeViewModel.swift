import Foundation
import Observation

/// Estado e orquestração do Modo Direção (SPEC §1.2, Fluxo B).
@MainActor
@Observable
final class DrivingModeViewModel {
    enum State: Equatable {
        case idle
        case requestingPermission
        case listening(partial: String)
        case processing(String)
        case opened(URL, simulated: Bool)
        case error(String)
    }

    static let recentLimit = 5

    private(set) var state: State = .idle
    private(set) var shortcuts: [ShortcutCandidate] = []
    private(set) var recentCommands: [RecentCommand] = []
    /// Contadores usados como gatilho de `.sensoryFeedback`.
    private(set) var errorFeedbackCount = 0
    private(set) var successFeedbackCount = 0

    @ObservationIgnored private let speech: any SpeechRecognizing
    @ObservationIgnored private let audio: AudioSessionCoordinator
    @ObservationIgnored private let opener: URLOpening
    @ObservationIgnored private let repository: ShortcutRepositoryProtocol
    @ObservationIgnored private let regionProvider: @MainActor () -> AmazonMusicRegion
    @ObservationIgnored private let isSimulationMode: @MainActor () -> Bool
    @ObservationIgnored private let now: () -> Date

    init(
        speech: any SpeechRecognizing,
        audio: AudioSessionCoordinator,
        opener: URLOpening,
        repository: ShortcutRepositoryProtocol,
        regionProvider: @escaping @MainActor () -> AmazonMusicRegion,
        isSimulationMode: @escaping @MainActor () -> Bool,
        now: @escaping () -> Date = { Date() }
    ) {
        self.speech = speech
        self.audio = audio
        self.opener = opener
        self.repository = repository
        self.regionProvider = regionProvider
        self.isSimulationMode = isSimulationMode
        self.now = now
    }

    var isListening: Bool {
        if case .listening = state { return true }
        return false
    }

    var isBusy: Bool {
        switch state {
        case .requestingPermission, .processing: return true
        default: return false
        }
    }

    // MARK: - Voz

    func toggleListening() async {
        if isListening {
            stopListening()
        } else {
            await startListening()
        }
    }

    func startListening() async {
        guard !isListening, !isBusy else { return }

        state = .requestingPermission
        let authorization = await speech.requestAuthorization()
        guard authorization == .authorized else {
            fail(SpeechRecognitionError.notAuthorized.errorDescription ?? "")
            return
        }

        do {
            try audio.activateForRecording()
        } catch {
            audio.deactivateAndNotifyOthers()
            fail("Não foi possível acessar o microfone.")
            return
        }

        state = .listening(partial: "")
        do {
            let transcript = try await speech.startListening { [weak self] partial in
                guard let self, self.isListening else { return }
                self.state = .listening(partial: partial)
            }
            audio.deactivateAndNotifyOthers()
            await execute(transcript, source: .drivingMode)
        } catch SpeechRecognitionError.cancelled {
            audio.deactivateAndNotifyOthers()
            state = .idle
        } catch {
            audio.deactivateAndNotifyOthers()
            fail(error.localizedDescription)
        }
    }

    /// Encerra a escuta e processa o que já foi transcrito.
    func stopListening() {
        speech.stopListening()
    }

    /// Descarta a escuta; o Amazon Music retoma via `.notifyOthersOnDeactivation`.
    func cancelListening() {
        speech.cancel()
    }

    // MARK: - Execução

    func execute(_ rawText: String, source: CommandSource) async {
        state = .processing(rawText)
        let resolution: BridgeResolution
        do {
            let candidates = try repository.allShortcuts().map(\.candidate)
            resolution = try AmazonMusicBridge(region: regionProvider()).resolve(rawText, shortcuts: candidates)
        } catch {
            fail(error.localizedDescription)
            return
        }
        await open(resolution.url, shortcutID: resolution.shortcutID, rawText: rawText, source: source)
    }

    /// Modo de simulação: comando digitado, sem sessão de áudio.
    func submitSimulatedTranscript(_ text: String) async {
        await execute(text, source: .simulation)
    }

    func play(_ shortcut: ShortcutCandidate) async {
        await open(shortcut.url, shortcutID: shortcut.id, rawText: shortcut.primaryAlias, source: .shortcutGrid)
    }

    func replay(_ command: RecentCommand) async {
        if let url = command.resolvedURL {
            await open(url, shortcutID: command.matchedShortcutID, rawText: command.rawTranscript, source: .shortcutGrid)
        } else {
            await execute(command.rawTranscript, source: .shortcutGrid)
        }
    }

    func refresh() {
        shortcuts = ((try? repository.allShortcuts()) ?? [])
            .map(\.candidate)
            .sorted { lhs, rhs in
                let left = lhs.lastPlayedAt ?? .distantPast
                let right = rhs.lastPlayedAt ?? .distantPast
                if left != right { return left > right }
                return lhs.primaryAlias.localizedCaseInsensitiveCompare(rhs.primaryAlias) == .orderedAscending
            }
        recentCommands = (try? repository.recentCommands(limit: Self.recentLimit)) ?? []
    }

    func dismissStatus() {
        guard !isListening, !isBusy else { return }
        state = .idle
    }

    // MARK: - Private

    private func open(_ url: URL, shortcutID: UUID?, rawText: String, source: CommandSource) async {
        state = .processing(rawText)
        let opened = await opener.open(url)
        guard opened else {
            fail("Não foi possível abrir o Amazon Music.")
            return
        }
        let date = now()
        _ = try? repository.recordCommand(
            rawTranscript: rawText,
            resolvedURL: url,
            matchedShortcutID: shortcutID,
            source: source,
            at: date
        )
        if let shortcutID {
            try? repository.markPlayed(shortcutID: shortcutID, at: date)
        }
        refresh()
        successFeedbackCount += 1
        state = .opened(url, simulated: isSimulationMode())
    }

    private func fail(_ message: String) {
        errorFeedbackCount += 1
        state = .error(message)
    }
}
