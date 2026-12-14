import AVFoundation
import Foundation
import Observation
import SwiftData

/// Composition Root: instancia os serviços reais e guarda as preferências globais.
@MainActor
@Observable
final class AppEnvironment {
    static let simulationModeKey = "simulationMode"
    static let simulationLaunchArgument = "-VDSimulationMode"

    let modelContainer: ModelContainer
    let repository: ShortcutRepository
    let speech: any SpeechRecognizing
    let audioCoordinator: AudioSessionCoordinator
    let simulationLog: SimulationLog
    let urlOpener: ModeAwareURLOpener

    private let regionStore: RegionStore
    private let defaults: UserDefaults
    private var storedRegion: AmazonMusicRegion
    private var storedSimulationMode: Bool

    init(
        modelContainer: ModelContainer,
        speech: any SpeechRecognizing,
        audioSession: AudioSessionManaging,
        systemOpener: URLOpening,
        defaults: UserDefaults,
        arguments: [String] = ProcessInfo.processInfo.arguments
    ) {
        let simulationLog = SimulationLog()
        let regionStore = RegionStore(defaults: defaults)
        let simulationMode = Self.initialSimulationMode(defaults: defaults, arguments: arguments)

        self.modelContainer = modelContainer
        self.repository = ShortcutRepository(container: modelContainer)
        self.speech = speech
        self.audioCoordinator = AudioSessionCoordinator(session: audioSession)
        self.simulationLog = simulationLog
        self.urlOpener = ModeAwareURLOpener(
            system: systemOpener,
            simulated: SimulatedURLOpener(log: simulationLog),
            isSimulationMode: simulationMode
        )
        self.regionStore = regionStore
        self.defaults = defaults
        self.storedRegion = regionStore.region
        self.storedSimulationMode = simulationMode
    }

    static func live() -> AppEnvironment {
        AppEnvironment(
            modelContainer: SharedModelContainer.shared,
            speech: SpeechRecognitionService(),
            audioSession: AVAudioSession.sharedInstance(),
            systemOpener: SystemURLOpener(),
            defaults: AppGroup.userDefaults
        )
    }

    var region: AmazonMusicRegion {
        get { storedRegion }
        set {
            storedRegion = newValue
            regionStore.region = newValue
        }
    }

    /// Modo de simulação: links vão para o `SimulationLog` e o Modo Direção aceita comandos digitados.
    var isSimulationMode: Bool {
        get { storedSimulationMode }
        set {
            storedSimulationMode = newValue
            urlOpener.isSimulationMode = newValue
            defaults.set(newValue, forKey: Self.simulationModeKey)
        }
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    /// Argumento de lançamento > preferência salva > padrão (ligado no Simulador, desligado no aparelho).
    static func initialSimulationMode(defaults: UserDefaults, arguments: [String]) -> Bool {
        if arguments.contains(simulationLaunchArgument) { return true }
        if defaults.object(forKey: simulationModeKey) != nil {
            return defaults.bool(forKey: simulationModeKey)
        }
        return isSimulator
    }

    func makeDrivingModeViewModel() -> DrivingModeViewModel {
        DrivingModeViewModel(
            speech: speech,
            audio: audioCoordinator,
            opener: urlOpener,
            repository: repository,
            regionProvider: { [weak self] in self?.region ?? .defaultRegion() },
            isSimulationMode: { [weak self] in self?.isSimulationMode ?? false }
        )
    }
}
