import SwiftData
import XCTest
@testable import VoiceDriveMusic

@MainActor
final class ShortcutRepositoryAndShareTests: XCTestCase {
    private var container: ModelContainer!
    private var repository: ShortcutRepository!

    override func setUp() async throws {
        try await super.setUp()
        let (container, repository) = try TestFixtures.makeRepository()
        self.container = container
        self.repository = repository
    }

    override func tearDown() async throws {
        repository = nil
        container = nil
        try await super.tearDown()
    }

    func testRepositoryCRUDAndAliasValidation() throws {
        let created = try repository.addShortcut(
            title: "",
            voiceAlias: "  Treino Pesado ",
            alternateAliases: ["academia", "ACADEMIA", "treino pesado", "corrida"],
            url: TestFixtures.playlistURL
        )

        XCTAssertEqual(created.title, "Treino Pesado")
        XCTAssertEqual(created.voiceAlias, "Treino Pesado")
        XCTAssertEqual(created.alternateAliases, ["academia", "corrida"])
        XCTAssertEqual(created.kind, .playlist)

        // Duplicata sem acento / maiúsculas deve falhar.
        XCTAssertThrowsError(
            try repository.addShortcut(
                title: "Outro",
                voiceAlias: "treino pesado",
                alternateAliases: [],
                url: TestFixtures.albumURL
            )
        ) { error in
            XCTAssertEqual(error as? ShortcutRepositoryError, .duplicateAlias("treino pesado"))
        }

        // Apelido vazio deve falhar.
        XCTAssertThrowsError(
            try repository.addShortcut(
                title: "Sem apelido",
                voiceAlias: "   ",
                alternateAliases: [],
                url: TestFixtures.albumURL
            )
        ) { error in
            XCTAssertEqual(error as? ShortcutRepositoryError, .emptyAlias)
        }

        try repository.delete(created)
        XCTAssertTrue(try repository.allShortcuts().isEmpty)
    }

    func testHistoryPrunesBeyondMaximumLimit() throws {
        for index in 0..<(ShortcutRepository.maxRecentCommands + 5) {
            try repository.recordCommand(
                rawTranscript: "comando \(index)",
                resolvedURL: TestFixtures.playlistURL,
                matchedShortcutID: nil,
                source: .drivingMode,
                at: Date(timeIntervalSince1970: TimeInterval(index))
            )
        }

        let all = try repository.recentCommands(limit: 100)
        XCTAssertEqual(all.count, ShortcutRepository.maxRecentCommands)
        XCTAssertEqual(all.first?.rawTranscript, "comando \(ShortcutRepository.maxRecentCommands + 4)")
    }

    func testShortcutKindInferenceAndAliasListParser() {
        XCTAssertEqual(ShortcutKind.infer(from: URL(string: "https://music.amazon.com.br/user-playlists/1")!), .playlist)
        XCTAssertEqual(ShortcutKind.infer(from: URL(string: "https://music.amazon.com.br/playlists/B01")!), .playlist)
        XCTAssertEqual(ShortcutKind.infer(from: URL(string: "https://music.amazon.com.br/albums/B01")!), .album)
        XCTAssertEqual(ShortcutKind.infer(from: URL(string: "https://music.amazon.com.br/artists/B01")!), .artist)
        XCTAssertEqual(ShortcutKind.infer(from: URL(string: "https://music.amazon.com.br/tracks/B01")!), .track)
        XCTAssertEqual(ShortcutKind.infer(from: URL(string: "https://music.amazon.com.br/stations/B01")!), .other)

        for kind in ShortcutKind.allCases {
            XCTAssertFalse(kind.displayName.isEmpty)
            XCTAssertFalse(kind.systemImage.isEmpty)
        }

        XCTAssertEqual(AliasListParser.parse("academia, malhação; corrida\npuxado"), ["academia", "malhação", "corrida", "puxado"])
    }

    func testSimulationLogAndModeAwareURLOpener() async {
        let system = MockURLOpener()
        let log = SimulationLog()
        let simulated = SimulatedURLOpener(log: log)
        let opener = ModeAwareURLOpener(system: system, simulated: simulated, isSimulationMode: true)

        _ = await opener.open(TestFixtures.playlistURL)
        XCTAssertTrue(system.openedURLs.isEmpty)
        XCTAssertEqual(log.entries.map(\.url), [TestFixtures.playlistURL])

        opener.isSimulationMode = false
        _ = await opener.open(TestFixtures.albumURL)
        XCTAssertEqual(system.openedURLs, [TestFixtures.albumURL])
        XCTAssertEqual(log.entries.count, 1)

        for index in 0..<(SimulationLog.maxEntries + 5) {
            log.append(URL(string: "https://music.amazon.com.br/tracks/\(index)")!)
        }
        XCTAssertEqual(log.entries.count, SimulationLog.maxEntries)
        log.clear()
        XCTAssertTrue(log.entries.isEmpty)
    }

    func testShareExtensionModelIngestsTextSuggestsAliasAndSaves() throws {
        let repo = repository!
        var finishedWithSave: Bool?
        let model = ShareExtensionModel(makeRepository: { repo })
        model.onFinish = { saved in finishedWithSave = saved }

        model.ingest(text: "Ouça \"Rock Clássico\" no Amazon Music")
        XCTAssertNil(model.detectedURL)
        XCTAssertNotNil(model.errorMessage)

        model.ingest(text: "https://music.amazon.com.br/user-playlists/pl999?ref=dm_sh_1")
        XCTAssertEqual(model.detectedURL?.absoluteString, "https://music.amazon.com.br/user-playlists/pl999")
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(model.title, "Rock Clássico")
        XCTAssertEqual(model.voiceAlias, "rock clássico")
        XCTAssertTrue(model.canSave)

        model.alternateAliasesText = "clássicos, estrada"
        model.save()

        XCTAssertTrue(model.isSaved)
        XCTAssertEqual(finishedWithSave, true)
        let saved = try repo.allShortcuts()
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved[0].alternateAliases, ["clássicos", "estrada"])
    }

    func testShareExtensionModelMarkNoContentAndCancel() {
        let repo = repository!
        var finishedWithSave: Bool?
        let model = ShareExtensionModel(makeRepository: { repo })
        model.onFinish = { saved in finishedWithSave = saved }

        model.markNoContent()
        XCTAssertNotNil(model.errorMessage)
        XCTAssertFalse(model.canSave)

        model.cancel()
        XCTAssertEqual(finishedWithSave, false)
    }

    func testSpeechErrorsAppEnvironmentAndCommandSourceMetadata() throws {
        let allSpeechErrors: [SpeechRecognitionError] = [
            .notAuthorized,
            .microphoneDenied,
            .recognizerUnavailable,
            .alreadyListening,
            .cancelled,
            .noSpeechDetected,
            .audioEngineFailure("falha simulada"),
        ]
        for err in allSpeechErrors {
            XCTAssertFalse((err.errorDescription ?? "").isEmpty)
        }

        let liveSpeech = SpeechRecognitionService()
        XCTAssertFalse(liveSpeech.isListening)
        liveSpeech.stopListening()
        liveSpeech.cancel()

        for source in CommandSource.allCases {
            XCTAssertFalse(source.displayName.isEmpty)
        }

        let suiteName = "AppEnvironmentTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertTrue(
            AppEnvironment.initialSimulationMode(
                defaults: defaults,
                arguments: [AppEnvironment.simulationLaunchArgument]
            )
        )
        defaults.set(false, forKey: AppEnvironment.simulationModeKey)
        XCTAssertFalse(AppEnvironment.initialSimulationMode(defaults: defaults, arguments: []))

        let env = AppEnvironment(
            modelContainer: container,
            speech: MockSpeechRecognizer(),
            audioSession: MockAudioSessionManager(),
            systemOpener: MockURLOpener(),
            defaults: defaults,
            arguments: []
        )
        XCTAssertFalse(env.isSimulationMode)
        env.isSimulationMode = true
        XCTAssertTrue(env.urlOpener.isSimulationMode)
        env.region = .us
        XCTAssertEqual(env.region, .us)
        _ = env.makeDrivingModeViewModel()
    }
}
