import AppIntents
import SwiftData
import XCTest
@testable import VoiceDriveMusic

@MainActor
final class PlayAmazonMusicIntentTests: XCTestCase {
    private var container: ModelContainer!
    private var repository: ShortcutRepository!
    private let fixedDate = Date(timeIntervalSince1970: 1_750_000_000)

    override func setUp() async throws {
        try await super.setUp()
        let (container, repository) = try TestFixtures.makeRepository()
        self.container = container
        self.repository = repository

        let repo = repository
        let date = fixedDate
        PlayAmazonMusicIntent.makeHandler = {
            IntentCommandHandler(repository: repo, region: .br, now: { date })
        }
    }

    override func tearDown() async throws {
        PlayAmazonMusicIntent.makeHandler = { IntentCommandHandler.live() }
        repository = nil
        container = nil
        try await super.tearDown()
    }

    func testPerformWithMatchingSavedShortcutReturnsCanonicalURLAndPersistsSiriCommand() async throws {
        let saved = try repository.addShortcut(
            title: "Treino Pesado",
            voiceAlias: "treino pesado",
            alternateAliases: ["academia"],
            url: TestFixtures.playlistURL
        )

        let intent = PlayAmazonMusicIntent(request: "Tocar treino pesado")
        let resolution = try intent.resolveDestination()
        XCTAssertEqual(resolution, .shortcut(id: saved.id, url: TestFixtures.playlistURL))

        // Executa também o `perform()` real do AppIntent para validar o container OpensIntent.
        _ = try await PlayAmazonMusicIntent(request: "academia").perform()

        let recents = try repository.recentCommands(limit: 10)
        XCTAssertEqual(recents.count, 2)
        XCTAssertEqual(recents[0].source, .siri)
        XCTAssertEqual(recents[0].resolvedURL, TestFixtures.playlistURL)
        XCTAssertEqual(recents[0].matchedShortcutID, saved.id)
        XCTAssertEqual(try repository.shortcut(id: saved.id)?.lastPlayedAt, fixedDate)
    }

    func testPerformWithExplicitShortcutEntityResolvesDirectly() async throws {
        let saved = try repository.addShortcut(
            title: "Rock 80",
            voiceAlias: "rock anos 80",
            alternateAliases: [],
            url: TestFixtures.albumURL
        )
        let entity = ShortcutAppEntity(candidate: saved.candidate)

        let intent = PlayAmazonMusicIntent(request: nil, shortcut: entity)
        let resolution = try intent.resolveDestination()
        XCTAssertEqual(resolution, .shortcut(id: saved.id, url: TestFixtures.albumURL))

        _ = try await intent.perform()
        let recents = try repository.recentCommands(limit: 5)
        XCTAssertFalse(recents.isEmpty)
        XCTAssertEqual(recents[0].source, .siri)
        XCTAssertEqual(recents[0].matchedShortcutID, saved.id)
    }

    func testPerformWithFreeQueryReturnsSearchURLAndPersistsSiriHistory() throws {
        let intent = PlayAmazonMusicIntent(request: "Tocar Legião Urbana")
        let resolution = try intent.resolveDestination()

        XCTAssertEqual(resolution.url.absoluteString, "https://music.amazon.com.br/search/Legi%C3%A3o%20Urbana")
        XCTAssertNil(resolution.shortcutID)

        let recents = try repository.recentCommands(limit: 5)
        XCTAssertEqual(recents.count, 1)
        XCTAssertEqual(recents[0].rawTranscript, "Tocar Legião Urbana")
        XCTAssertEqual(recents[0].source, .siri)
        XCTAssertNil(recents[0].matchedShortcutID)
    }

    func testEmptyInputThrowsFriendlyErrorWithoutPersistingCommand() async throws {
        for raw in [nil, "", "   ", "tocar"] {
            let intent = PlayAmazonMusicIntent(request: raw)
            do {
                _ = try await intent.perform()
                XCTFail("Esperava erro para entrada vazia: \(String(describing: raw))")
            } catch {
                // AppIntents lança NeedsValueError amigável pedindo o que tocar.
                XCTAssertNotNil(error)
            }
        }
        XCTAssertTrue(try repository.recentCommands(limit: 10).isEmpty)
    }

    func testPlayIntentDoesNotOpenAppWhenRunAndPerformsWithOpenURLIntent() async throws {
        XCTAssertFalse(PlayAmazonMusicIntent.openAppWhenRun)

        let intent = PlayAmazonMusicIntent(request: "Tocar Legião Urbana")
        _ = try await intent.perform()

        let recents = try repository.recentCommands(limit: 5)
        XCTAssertEqual(recents.count, 1)
        XCTAssertEqual(recents[0].rawTranscript, "Tocar Legião Urbana")
        XCTAssertEqual(recents[0].resolvedURL?.absoluteString, "https://music.amazon.com.br/search/Legi%C3%A3o%20Urbana")
        XCTAssertEqual(recents[0].source, .siri)
        XCTAssertNil(recents[0].matchedShortcutID)
    }

    func testShortcutEntityQueryFilterAndShortcutsRegistration() {
        let first = TestFixtures.candidate(["treino pesado"], url: TestFixtures.playlistURL)
        let second = TestFixtures.candidate(["mpb relax"], url: TestFixtures.albumURL)

        XCTAssertEqual(ShortcutEntityQuery.filter([first, second], matching: "").count, 2)
        XCTAssertEqual(ShortcutEntityQuery.filter([first, second], matching: "treino").map(\.id), [first.id])
        XCTAssertEqual(ShortcutEntityQuery.filter([first, second], matching: "treino pesada").map(\.id), [first.id])

        let entity = ShortcutAppEntity(candidate: first)
        XCTAssertEqual(entity.id, first.id)
        XCTAssertEqual(entity.alias, "treino pesado")
        XCTAssertEqual(VoiceDriveShortcuts.appShortcuts.count, 1)
    }

    func testSpokenDialogForSavedShortcutAndFreeSearch() async throws {
        let saved = try repository.addShortcut(
            title: "Treino Pesado",
            voiceAlias: "treino pesado",
            alternateAliases: ["academia"],
            url: TestFixtures.playlistURL
        )

        let matched = try PlayAmazonMusicIntent(request: "Tocar academia").resolveIntent()
        XCTAssertEqual(matched.destination, .shortcut(id: saved.id, url: TestFixtures.playlistURL))
        XCTAssertEqual(matched.spokenDialog, "Abrindo treino pesado no Amazon Music.")

        let entity = ShortcutAppEntity(candidate: saved.candidate)
        let byEntity = try PlayAmazonMusicIntent(request: nil, shortcut: entity).resolveIntent()
        XCTAssertEqual(byEntity.spokenDialog, "Abrindo treino pesado no Amazon Music.")

        let search = try PlayAmazonMusicIntent(request: "Tocar Legião Urbana").resolveIntent()
        XCTAssertEqual(search.spokenDialog, "Buscando Legião Urbana no Amazon Music.")

        _ = try await PlayAmazonMusicIntent(request: "Tocar Legião Urbana").perform()

        let fallbackDialog = IntentCommandHandler.spokenDialog(
            for: .shortcut(id: UUID(), url: TestFixtures.playlistURL),
            shortcuts: []
        )
        XCTAssertEqual(fallbackDialog, "Abrindo atalho no Amazon Music.")
    }

    func testSiriRequestWithAmazonMusicSuffixResolvesCleanly() async throws {
        let saved = try repository.addShortcut(
            title: "Treino Pesado",
            voiceAlias: "treino pesado",
            alternateAliases: [],
            url: TestFixtures.playlistURL
        )

        let shortcutResult = try PlayAmazonMusicIntent(request: "Tocar treino pesado no Amazon Music").resolveIntent()
        XCTAssertEqual(shortcutResult.destination, .shortcut(id: saved.id, url: TestFixtures.playlistURL))
        XCTAssertEqual(shortcutResult.spokenDialog, "Abrindo treino pesado no Amazon Music.")

        let searchResult = try PlayAmazonMusicIntent(request: "Play Coldplay on Amazon Music").resolveIntent()
        XCTAssertEqual(searchResult.destination.url.absoluteString, "https://music.amazon.com.br/search/Coldplay")
        XCTAssertEqual(searchResult.spokenDialog, "Buscando Coldplay no Amazon Music.")

        for emptyRequest in ["play on amazon music", "tocar no amazon music"] {
            do {
                _ = try await PlayAmazonMusicIntent(request: emptyRequest).perform()
                XCTFail("Esperava erro para comando só com verbo + sufixo: \(emptyRequest)")
            } catch {
                XCTAssertNotNil(error)
            }
        }
    }

    func testPlayIntentTitleAvoidsSiriHijackTriggers() {
        let title = String(localized: PlayAmazonMusicIntent.title)
        XCTAssertFalse(title.localizedCaseInsensitiveContains("Amazon Music"))
        XCTAssertFalse(title.localizedCaseInsensitiveContains("Tocar"))
    }

    func testIntentCommandHandlerResolveDelegatesToResolveWithDialog() throws {
        let date = fixedDate
        let handler = IntentCommandHandler(repository: repository, region: .br, now: { date })
        let destination = try handler.resolve(request: "Play Coldplay on Amazon Music", shortcutID: nil)
        XCTAssertEqual(destination.url.absoluteString, "https://music.amazon.com.br/search/Coldplay")
    }
}
