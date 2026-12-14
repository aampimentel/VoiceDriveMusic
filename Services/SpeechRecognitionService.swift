import AVFoundation
import Foundation
import Speech

enum SpeechAuthorizationState: Equatable, Sendable {
    case authorized
    case denied
    case restricted
    case notDetermined
}

enum SpeechRecognitionError: Error, Equatable, LocalizedError {
    case notAuthorized
    case microphoneDenied
    case recognizerUnavailable
    case alreadyListening
    case cancelled
    case noSpeechDetected
    case audioEngineFailure(String)

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Permita o reconhecimento de fala em Ajustes."
        case .microphoneDenied:
            return "Permita o acesso ao microfone em Ajustes."
        case .recognizerUnavailable:
            return "Reconhecimento de fala indisponível no momento."
        case .alreadyListening:
            return "Já estou ouvindo."
        case .cancelled:
            return "Escuta cancelada."
        case .noSpeechDetected:
            return "Não ouvi nada. Tente novamente."
        case .audioEngineFailure(let detail):
            return "Falha no microfone: \(detail)"
        }
    }
}

/// Abstração do reconhecimento de fala para permitir testes com mocks.
@MainActor
protocol SpeechRecognizing: AnyObject {
    var isListening: Bool { get }
    var supportsOnDeviceRecognition: Bool { get }
    func requestAuthorization() async -> SpeechAuthorizationState
    /// Começa a ouvir e retorna a transcrição final (fim por silêncio, `stopListening()` ou resultado final).
    /// Lança `SpeechRecognitionError.cancelled` se `cancel()` for chamado.
    func startListening(onPartialResult: @escaping @MainActor (String) -> Void) async throws -> String
    func stopListening()
    func cancel()
}

/// Implementação real com `SFSpeechRecognizer` + `AVAudioEngine`.
///
/// Pressupõe que o `AudioSessionCoordinator` já ativou a sessão `.record` antes de `startListening`.
/// Usa reconhecimento on-device quando o idioma suportar; caso contrário, cai para o servidor da Apple.
@MainActor
final class SpeechRecognitionService: SpeechRecognizing {
    /// Silêncio após a última fala que encerra a escuta.
    static let silenceTimeout: Duration = .seconds(2)
    /// Tempo máximo esperando a primeira palavra.
    static let initialTimeout: Duration = .seconds(6)

    private let recognizer: SFSpeechRecognizer?
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var continuation: CheckedContinuation<String, Error>?
    private var silenceTask: Task<Void, Never>?
    private var onPartialResult: (@MainActor (String) -> Void)?
    private var latestTranscript = ""

    private(set) var isListening = false

    init(locale: Locale = Locale(identifier: "pt-BR")) {
        recognizer = SFSpeechRecognizer(locale: locale) ?? SFSpeechRecognizer()
    }

    var supportsOnDeviceRecognition: Bool {
        recognizer?.supportsOnDeviceRecognition ?? false
    }

    func requestAuthorization() async -> SpeechAuthorizationState {
        let speechStatus = await Self.requestSpeechAuthorization()
        guard speechStatus == .authorized else { return Self.map(speechStatus) }
        let microphoneGranted = await AVAudioApplication.requestRecordPermission()
        return microphoneGranted ? .authorized : .denied
    }

    func startListening(onPartialResult: @escaping @MainActor (String) -> Void) async throws -> String {
        guard !isListening else { throw SpeechRecognitionError.alreadyListening }
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else { throw SpeechRecognitionError.notAuthorized }
        guard AVAudioApplication.shared.recordPermission == .granted else { throw SpeechRecognitionError.microphoneDenied }
        guard let recognizer, recognizer.isAvailable else { throw SpeechRecognitionError.recognizerUnavailable }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .search
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.makeTapBlock(for: request))
        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            throw SpeechRecognitionError.audioEngineFailure(error.localizedDescription)
        }

        self.request = request
        self.onPartialResult = onPartialResult
        latestTranscript = ""
        isListening = true

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            self.recognitionTask = recognizer.recognitionTask(
                with: request,
                resultHandler: Self.makeResultHandler { [weak self] text, isFinal, failed in
                    self?.handleResult(text: text, isFinal: isFinal, failed: failed)
                }
            )
            scheduleSilenceTimer(after: Self.initialTimeout)
        }
    }

    func stopListening() {
        finish(.success(latestTranscript))
    }

    func cancel() {
        finish(.failure(.cancelled))
    }

    // MARK: - Private

    private func handleResult(text: String?, isFinal: Bool, failed: Bool) {
        guard isListening else { return }
        if let text, !text.isEmpty {
            latestTranscript = text
            onPartialResult?(text)
            scheduleSilenceTimer(after: Self.silenceTimeout)
        }
        if isFinal {
            finish(.success(latestTranscript))
        } else if failed {
            finish(latestTranscript.isEmpty ? .failure(.noSpeechDetected) : .success(latestTranscript))
        }
    }

    private func scheduleSilenceTimer(after timeout: Duration) {
        silenceTask?.cancel()
        silenceTask = Task { [weak self] in
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled, let self else { return }
            self.finish(.success(self.latestTranscript))
        }
    }

    private func finish(_ result: Result<String, SpeechRecognitionError>) {
        guard isListening else { return }
        isListening = false

        silenceTask?.cancel()
        silenceTask = nil
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        recognitionTask?.cancel()
        request = nil
        recognitionTask = nil
        onPartialResult = nil

        let continuation = self.continuation
        self.continuation = nil

        switch result {
        case .success(let text):
            let transcript = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if transcript.isEmpty {
                continuation?.resume(throwing: SpeechRecognitionError.noSpeechDetected)
            } else {
                continuation?.resume(returning: transcript)
            }
        case .failure(let error):
            continuation?.resume(throwing: error)
        }
    }

    // As closures abaixo rodam em threads de áudio/reconhecimento: são criadas fora do MainActor.

    nonisolated private static func makeTapBlock(for request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        return { buffer, _ in
            request.append(buffer)
        }
    }

    nonisolated private static func makeResultHandler(
        _ forward: @escaping @MainActor (String?, Bool, Bool) -> Void
    ) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        return { result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in
                forward(text, isFinal, failed)
            }
        }
    }

    nonisolated private static func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    nonisolated private static func map(_ status: SFSpeechRecognizerAuthorizationStatus) -> SpeechAuthorizationState {
        switch status {
        case .authorized: return .authorized
        case .denied: return .denied
        case .restricted: return .restricted
        case .notDetermined: return .notDetermined
        @unknown default: return .denied
        }
    }
}
