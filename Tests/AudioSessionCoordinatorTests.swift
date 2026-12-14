import AVFoundation
import XCTest
@testable import VoiceDriveMusic

@MainActor
final class AudioSessionCoordinatorTests: XCTestCase {
    func testIdleCoordinatorNeverTouchesAudioSession() {
        let mock = MockAudioSessionManager()
        let coordinator = AudioSessionCoordinator(session: mock)

        XCTAssertFalse(coordinator.isActive)
        XCTAssertTrue(mock.calls.isEmpty)

        // Desativar quando já ocioso deve ser no-op seguro.
        coordinator.deactivateAndNotifyOthers()
        XCTAssertTrue(mock.calls.isEmpty)
    }

    func testActivateForRecordingConfiguresRecordMeasurementWithoutBluetoothHFP() throws {
        let mock = MockAudioSessionManager()
        let coordinator = AudioSessionCoordinator(session: mock)

        try coordinator.activateForRecording()

        XCTAssertTrue(coordinator.isActive)
        XCTAssertEqual(
            mock.calls,
            [
                .setCategory(.record, .measurement, []),
                .setActive(true, []),
            ]
        )
        XCTAssertFalse(AudioSessionCoordinator.recordingOptions.contains(.allowBluetooth))
        XCTAssertFalse(AudioSessionCoordinator.recordingOptions.contains(.allowBluetoothA2DP))
    }

    func testDeactivateNotifiesOtherAudioAppsAndIsIdempotent() throws {
        let mock = MockAudioSessionManager()
        let coordinator = AudioSessionCoordinator(session: mock)

        try coordinator.activateForRecording()
        coordinator.deactivateAndNotifyOthers()
        coordinator.deactivateAndNotifyOthers()

        XCTAssertFalse(coordinator.isActive)
        XCTAssertEqual(
            mock.calls,
            [
                .setCategory(.record, .measurement, []),
                .setActive(true, []),
                .setActive(false, .notifyOthersOnDeactivation),
            ]
        )
    }

    func testSetCategoryFailureLeavesCoordinatorInactive() {
        let mock = MockAudioSessionManager()
        mock.failOnSetCategory = true
        let coordinator = AudioSessionCoordinator(session: mock)

        XCTAssertThrowsError(try coordinator.activateForRecording())
        XCTAssertFalse(coordinator.isActive)
    }

    func testActivateFailureLeavesCoordinatorInactive() {
        let mock = MockAudioSessionManager()
        mock.failOnActivate = true
        let coordinator = AudioSessionCoordinator(session: mock)

        XCTAssertThrowsError(try coordinator.activateForRecording())
        XCTAssertFalse(coordinator.isActive)
    }
}
