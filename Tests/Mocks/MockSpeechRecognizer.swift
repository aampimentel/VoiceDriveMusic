import Foundation
@testable import VoiceDriveMusic

/// Reconhecedor controlado pelo teste: `startListening` fica suspenso até `finish(with:)`, `fail(with:)` ou `cancel()`.
@MainActor
final class MockSpeechRecognizer: SpeechRecognizing {
    var authorizationResult: SpeechAuthorizationState = .authorized
    var startError: Error?
    var supportsOnDeviceRecognition = true

    private(set) var isListening = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private(set) var cancelCount = 0

    private var continuation: CheckedContinuation<String, Error>?
    private var partialHandler: (@MainActor (String) -> Void)?
    private var lastPartial = ""

    func requestAuthorization() async -> SpeechAuthorizationState {
        authorizationResult
    }

    func startListening(onPartialResult: @escaping @MainActor (String) -> Void) async throws -> String {
        startCount += 1
        if let startError { throw startError }
        partialHandler = onPartialResult
        isListening = true
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
        }
    }

    func emitPartial(_ text: String) {
        lastPartial = text
        partialHandler?(text)
    }

    func finish(with transcript: String) {
        resume { $0.resume(returning: transcript) }
    }

    func fail(with error: Error) {
        resume { $0.resume(throwing: error) }
    }

    func stopListening() {
        stopCount += 1
        finish(with: lastPartial)
    }

    func cancel() {
        cancelCount += 1
        fail(with: SpeechRecognitionError.cancelled)
    }

    private func resume(_ body: (CheckedContinuation<String, Error>) -> Void) {
        guard let continuation else { return }
        self.continuation = nil
        isListening = false
        partialHandler = nil
        body(continuation)
    }
}
