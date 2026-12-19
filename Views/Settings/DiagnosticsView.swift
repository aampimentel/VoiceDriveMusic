import AVFoundation
import Speech
import SwiftUI
import UIKit

/// Diagnóstico: permissões, ambiente, teste de resolução (dry-run) e links registrados na simulação.
struct DiagnosticsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var dryRunInput = ""
    @State private var refreshToken = UUID()

    var body: some View {
        List {
            Section("Permissões") {
                LabeledContent("Reconhecimento de fala", value: speechStatusText)
                LabeledContent("Microfone", value: microphoneStatusText)
                LabeledContent(
                    "Reconhecimento on-device",
                    value: environment.speech.supportsOnDeviceRecognition ? "Suportado" : "Indisponível (usa servidor)"
                )
            }
            .id(refreshToken)

            Section("Ambiente") {
                LabeledContent("Dispositivo", value: AppEnvironment.isSimulator ? "Simulador" : "iPhone físico")
                LabeledContent("App Group", value: AppGroup.containerURL != nil ? "Disponível" : "Indisponível (armazenamento local)")
                LabeledContent("Região", value: environment.region.baseURL.host() ?? "-")
                LabeledContent("Modo de simulação", value: environment.isSimulationMode ? "Ligado" : "Desligado")
                LabeledContent("App Amazon Music", value: isAmazonMusicInstalled ? "Detectado" : "Não detectado")
            }

            Section {
                TextField("ex.: tocar treino pesado", text: $dryRunInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !dryRunInput.isEmpty {
                    dryRunResult
                }
            } header: {
                Text("Testar resolução (sem abrir)")
            }

            Section {
                if environment.simulationLog.entries.isEmpty {
                    Text("Nenhum link registrado.").foregroundStyle(.secondary)
                } else {
                    ForEach(environment.simulationLog.entries) { entry in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.url.absoluteString)
                                .font(.caption.monospaced())
                                .textSelection(.enabled)
                            Text(entry.date.formatted(date: .omitted, time: .standard))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button("Limpar registros", role: .destructive) {
                        environment.simulationLog.clear()
                    }
                }
            } header: {
                Text("Links registrados (simulação)")
            }
        }
        .navigationTitle("Diagnóstico")
        .refreshable { refreshToken = UUID() }
    }

    private var dryRunResult: some View {
        let parser = CommandParser()
        let bridge = AmazonMusicBridge(region: environment.region)
        let candidates = ((try? environment.repository.allShortcuts()) ?? []).map(\.candidate)

        return VStack(alignment: .leading, spacing: 6) {
            switch parser.parse(dryRunInput) {
            case .empty:
                Text("Comando vazio — nenhuma URL seria aberta.").foregroundStyle(.orange)
            case .command(let command):
                Text("Termo: \(command.query)")
                Text("Normalizado: \(command.normalizedQuery)")
                Text("Qualificador: \(command.hint.rawValue)")
                if let resolution = try? bridge.resolve(command, shortcuts: candidates) {
                    let dialog = IntentCommandHandler.spokenDialog(for: resolution, shortcuts: candidates)
                    switch resolution {
                    case .shortcut:
                        Text("Resolução: atalho salvo").foregroundStyle(.green)
                    case .search:
                        Text("Resolução: busca no catálogo").foregroundStyle(.blue)
                    }
                    Text("Diálogo da Siri: “\(dialog)”")
                        .foregroundStyle(.secondary)
                    Text(resolution.url.absoluteString)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                }
            }
        }
        .font(.callout)
    }

    private var speechStatusText: String {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: return "Permitido"
        case .denied: return "Negado"
        case .restricted: return "Restrito"
        case .notDetermined: return "Não solicitado"
        @unknown default: return "Desconhecido"
        }
    }

    private var microphoneStatusText: String {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return "Permitido"
        case .denied: return "Negado"
        case .undetermined: return "Não solicitado"
        @unknown default: return "Desconhecido"
        }
    }

    private var isAmazonMusicInstalled: Bool {
        guard let url = URL(string: "amznmp3://") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }
}
