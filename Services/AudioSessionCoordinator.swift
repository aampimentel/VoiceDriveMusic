import AVFoundation
import Foundation

/// Abstração do `AVAudioSession` para permitir testes (as assinaturas coincidem com as do próprio `AVAudioSession`).
protocol AudioSessionManaging: AnyObject {
    func setCategory(
        _ category: AVAudioSession.Category,
        mode: AVAudioSession.Mode,
        options: AVAudioSession.CategoryOptions
    ) throws
    func setActive(_ active: Bool, options: AVAudioSession.SetActiveOptions) throws
}

extension AVAudioSession: AudioSessionManaging {}

/// Ciclo de vida estrito da sessão de áudio (SPEC §4.4).
///
/// - Repouso: a sessão nunca é ativada (o Amazon Music continua dono do "Now Playing"
///   e os botões do volante seguem controlando-o).
/// - Escuta: `.record` + `.measurement`, sem `.allowBluetooth` → microfone do iPhone, sem troca A2DP→HFP.
/// - Fim/cancelamento/erro: `setActive(false, .notifyOthersOnDeactivation)` para o Amazon Music retomar.
@MainActor
final class AudioSessionCoordinator {
    static let recordingCategory: AVAudioSession.Category = .record
    static let recordingMode: AVAudioSession.Mode = .measurement
    static let recordingOptions: AVAudioSession.CategoryOptions = []

    private let session: AudioSessionManaging
    private(set) var isActive = false

    init(session: AudioSessionManaging) {
        self.session = session
    }

    func activateForRecording() throws {
        try session.setCategory(Self.recordingCategory, mode: Self.recordingMode, options: Self.recordingOptions)
        try session.setActive(true, options: [])
        isActive = true
    }

    /// Idempotente: só desativa se esta classe ativou a sessão.
    func deactivateAndNotifyOthers() {
        guard isActive else { return }
        isActive = false
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }
}
