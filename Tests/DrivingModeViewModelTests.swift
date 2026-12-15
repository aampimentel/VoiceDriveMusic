import SwiftData
import XCTest
@testable import VoiceDriveMusic

@MainActor
final class DrivingModeViewModelTests: XCTestCase {
    private var container: ModelContainer!
    private var repository: ShortcutRepository!
    private var speech: MockSpeechRecognizer!
    private var audioSession: MockAudioSessionManager!
    private var audioCoordinator: AudioSessionCoordinator!
    private var opener: MockURLOpener!
    private var simulationEnabled = false
    private var currentTime = Date(timeIntervalSince1970: 1_760_000_000)

    override func setUp() async throws {
        try await super.setUp()
        let (container, repository) = try TestFixtures.makeRepository()
        self.container = container
        self.repository = repository
        self.speech = MockSpeechRecognizer()
        self.audioSession = MockAudioSessionManager()
        self.audioCoordinator = AudioSessionCoordinator(session: audioSession)
        self.opener = MockURLOpener()
        self.simulationEnabled = false
        self.currentTime = Date(timeIntervalSince1970: 1_760_000_000)
    }

    override func tearDown() async throws {
        opener = nil
        audioCoordinator = nil
        audioSession = nil
        speech = nil
        repository = nil
        container = nil
        try await super.tearDown()
    }

    private func makeViewModel(region: AmazonMusicRegion = .br) -> DrivingModeViewModel {
        DrivingModeViewModel(
            speech: speech,
            audio: audioCoordinator,
            opener: opener,
            repository: repository,
            regionProvider: { region },
            isSimulationMode: { [unowned self] in self.simulationEnabled },
            now: { [unowned self] in
                self.currentTime = self.currentTime.addingTimeInterval(1)
                return self.currentTime
            }
        )
    }

    func testFullListeningCycleActivatesRecordDeactivatesAndOpensResolvedURL() async throws {
        let saved = try repository.addShortcut(
            title: "Treino Pesado",
            voiceAlias: "treino pesado",
            alternateAliases: [],
            url: TestFixtures.playlistURL
        )
        let vm = makeViewModel()

        let task = Task { await vm.startListening() }
        await waitUntil { self.speech.isListening }

        XCTAssertTrue(vm.isListening)
        XCTAssertTrue(audioCoordinator.isActive)
        XCTAssertEqual(
            audioSession.calls,
            [
                .setCategory(.record, .measurement, []),
                .setActive(true, []),
            ]
        )

        speech.emitPartial("tocar treino")
        XCTAssertEqual(vm.state, .listening(partial: "tocar treino"))

        speech.finish(with: "Tocar treino pesado")
        await task.value

        XCTAssertFalse(vm.isListening)
        XCTAssertFalse(audioCoordinator.isActive)
        XCTAssertEqual(audioSession.calls.last, .setActive(false, .notifyOthersOnDeactivation))
        XCTAssertEqual(opener.openedURLs, [TestFixtures.playlistURL])
        XCTAssertEqual(vm.state, .opened(TestFixtures.playlistURL, simulated: false))
        XCTAssertEqual(vm.successFeedbackCount, 1)
        XCTAssertEqual(vm.recentCommands.first?.source, .drivingMode)
        XCTAssertEqual(vm.recentCommands.first?.matchedShortcutID, saved.id)
    }

    func testCancelListeningDeactivatesAudioWithNotifyOthersAndDoesNotOpenURL() async {
        let vm = makeViewModel()

        let task = Task { await vm.startListening() }
        await waitUntil { self.speech.isListening }

        vm.cancelListening()
        await task.value

        XCTAssertEqual(speech.cancelCount, 1)
        XCTAssertFalse(audioCoordinator.isActive)
        XCTAssertEqual(audioSession.calls.last, .setActive(false, .notifyOthersOnDeactivation))
        XCTAssertTrue(opener.openedURLs.isEmpty)
        XCTAssertEqual(vm.state, .idle)
        XCTAssertEqual(vm.errorFeedbackCount, 0)
    }

    func testToggleListeningStopsAndProcessesPartialTranscript() async {
        let vm = makeViewModel()

        let task = Task { await vm.toggleListening() }
        await waitUntil { self.speech.isListening }

        speech.emitPartial("Tocar Djavan")
        await vm.toggleListening()
        await task.value

        XCTAssertEqual(speech.stopCount, 1)
        XCTAssertEqual(
            opener.openedURLs.map(\.absoluteString),
            ["https://music.amazon.com.br/search/Djavan"]
        )
    }

    func testPermissionDeniedShowsErrorWithoutActivatingAudio() async {
        speech.authorizationResult = .denied
        let vm = makeViewModel()

        await vm.startListening()

        XCTAssertTrue(audioSession.calls.isEmpty)
        XCTAssertTrue(opener.openedURLs.isEmpty)
        XCTAssertEqual(vm.errorFeedbackCount, 1)
        if case .error = vm.state {
            // esperado
        } else {
            XCTFail("Esperava estado de erro, recebeu \(vm.state)")
        }
    }

    func testAudioActivationFailureShowsErrorAndDoesNotStartSpeech() async {
        audioSession.failOnActivate = true
        let vm = makeViewModel()

        await vm.startListening()

        XCTAssertEqual(speech.startCount, 0)
        XCTAssertTrue(opener.openedURLs.isEmpty)
        XCTAssertEqual(vm.errorFeedbackCount, 1)
    }

    func testNoSpeechDetectedDeactivatesAudioAndReportsError() async {
        let vm = makeViewModel()

        let task = Task { await vm.startListening() }
        await waitUntil { self.speech.isListening }
        speech.fail(with: SpeechRecognitionError.noSpeechDetected)
        await task.value

        XCTAssertFalse(audioCoordinator.isActive)
        XCTAssertEqual(audioSession.calls.last, .setActive(false, .notifyOthersOnDeactivation))
        XCTAssertTrue(opener.openedURLs.isEmpty)
        XCTAssertEqual(vm.errorFeedbackCount, 1)
    }

    func testPlayShortcutReplayRecentAndSimulatedCommand() async throws {
        simulationEnabled = true
        let saved = try repository.addShortcut(
            title: "Rock 80",
            voiceAlias: "rock 80",
            alternateAliases: [],
            url: TestFixtures.albumURL
        )
        let vm = makeViewModel(region: .us)
        vm.refresh()
        XCTAssertEqual(vm.shortcuts.count, 1)

        await vm.play(saved.candidate)
        XCTAssertEqual(opener.openedURLs.last, TestFixtures.albumURL)
        XCTAssertEqual(vm.state, .opened(TestFixtures.albumURL, simulated: true))

        await vm.submitSimulatedTranscript("Play Coldplay")
        XCTAssertEqual(opener.openedURLs.last?.absoluteString, "https://music.amazon.com/search/Coldplay")
        XCTAssertEqual(vm.recentCommands.first?.source, .simulation)

        let recent = try XCTUnwrap(vm.recentCommands.first)
        await vm.replay(recent)
        XCTAssertEqual(opener.openedURLs.count, 3)

        vm.dismissStatus()
        XCTAssertEqual(vm.state, .idle)
    }
}
