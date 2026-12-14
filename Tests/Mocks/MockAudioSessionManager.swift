import AVFoundation
import Foundation
@testable import VoiceDriveMusic

final class MockAudioSessionManager: AudioSessionManaging {
    enum Call: Equatable {
        case setCategory(AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)
        case setActive(Bool, AVAudioSession.SetActiveOptions)
    }

    struct SimulatedError: Error {}

    private(set) var calls: [Call] = []
    var failOnSetCategory = false
    var failOnActivate = false

    func setCategory(
        _ category: AVAudioSession.Category,
        mode: AVAudioSession.Mode,
        options: AVAudioSession.CategoryOptions
    ) throws {
        calls.append(.setCategory(category, mode, options))
        if failOnSetCategory { throw SimulatedError() }
    }

    func setActive(_ active: Bool, options: AVAudioSession.SetActiveOptions) throws {
        calls.append(.setActive(active, options))
        if active && failOnActivate { throw SimulatedError() }
    }
}
