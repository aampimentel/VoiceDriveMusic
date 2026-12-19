import AppIntents
import SwiftUI
import UIKit

/// Tela automotiva de alto contraste focada em Siri / CarPlay.
/// Mantém a tela acesa enquanto estiver ativa em primeiro plano e não toca na sessão de áudio.
struct DrivingModeView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.scenePhase) private var scenePhase

    let viewModel: DrivingModeViewModel

    @State private var simulatedCommand = ""

    var body: some View {
        GeometryReader { proxy in
            Group {
                if proxy.size.width > proxy.size.height {
                    HStack(alignment: .top, spacing: 24) {
                        ScrollView {
                            controls
                        }
                        .frame(maxWidth: .infinity)

                        grid(embedsScrollView: true)
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 20) {
                            controls
                            grid(embedsScrollView: false)
                        }
                    }
                }
            }
            .padding()
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            updateIdleTimer(for: scenePhase)
            viewModel.refresh()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: scenePhase) { _, newPhase in
            updateIdleTimer(for: newPhase)
            if newPhase == .active {
                viewModel.refresh()
            }
        }
        .sensoryFeedback(.error, trigger: viewModel.errorFeedbackCount)
        .sensoryFeedback(.success, trigger: viewModel.successFeedbackCount)
    }

    // MARK: - Subviews

    private var controls: some View {
        VStack(spacing: 16) {
            header
            siriCarPlayPanel
            status
            if environment.isSimulationMode {
                simulationInput
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var siriCarPlayPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Voz pela Siri no CarPlay", systemImage: "waveform.circle.fill")
                .font(.headline)
                .foregroundStyle(.white)

            SiriTipView(intent: PlayAmazonMusicIntent())
                .siriTipViewStyle(.dark)

            VStack(alignment: .leading, spacing: 6) {
                Text("Use o botão de voz do volante ou diga:")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Text("• “E aí Siri, pedir no VoiceDrive”")
                Text("• “E aí Siri, abrir treino no VoiceDrive”")
                Text("• “Hey Siri, ask VoiceDrive”")
            }
            .font(.footnote)
            .foregroundStyle(.white.opacity(0.75))
            .fixedSize(horizontal: false, vertical: true)

            Text("Não diga “tocar” nem “Amazon Music” para a Siri, senão o iOS desvia direto para o app Amazon Music.")
                .font(.caption)
                .foregroundStyle(.orange.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            ShortcutsLink()
                .shortcutsLinkStyle(.dark)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
    }

    private var header: some View {
        HStack {
            Label("VoiceDrive", systemImage: "car.fill")
                .font(.title2.bold())
                .foregroundStyle(.white)
            Spacer()
            if environment.isSimulationMode {
                Text("SIMULAÇÃO")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.orange, in: Capsule())
                    .foregroundStyle(.black)
                    .accessibilityLabel("Modo de simulação ativo")
            }
        }
    }

    private var status: some View {
        Text(statusText)
            .font(.callout.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(statusColor)
            .lineLimit(3)
            .frame(minHeight: 40)
            .onTapGesture { viewModel.dismissStatus() }
    }

    private var simulationInput: some View {
        HStack {
            TextField("Simular comando (ex.: tocar treino pesado)", text: $simulatedCommand)
                .textFieldStyle(.roundedBorder)
                .submitLabel(.send)
                .onSubmit(sendSimulatedCommand)
            Button("Enviar", action: sendSimulatedCommand)
                .buttonStyle(.borderedProminent)
                .disabled(simulatedCommand.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func grid(embedsScrollView: Bool) -> some View {
        ShortcutGridView(
            shortcuts: viewModel.shortcuts,
            recents: viewModel.recentCommands,
            onSelectShortcut: { shortcut in Task { await viewModel.play(shortcut) } },
            onSelectRecent: { command in Task { await viewModel.replay(command) } },
            embedsScrollView: embedsScrollView
        )
    }

    // MARK: - Helpers

    private var statusText: String {
        switch viewModel.state {
        case .idle:
            return "Peça músicas pela Siri no CarPlay ou toque em um atalho"
        case .requestingPermission:
            return "Verificando permissões…"
        case .listening(let partial):
            return partial.isEmpty ? "Ouvindo…" : "“\(partial)”"
        case .processing(let text):
            return "Abrindo “\(text)”…"
        case .opened(let url, let simulated):
            return simulated ? "Simulado: \(url.absoluteString)" : "Aberto no Amazon Music"
        case .error(let message):
            return message
        }
    }

    private var statusColor: Color {
        switch viewModel.state {
        case .error: return .red
        case .opened: return .green
        default: return .white
        }
    }

    private func sendSimulatedCommand() {
        let command = simulatedCommand
        simulatedCommand = ""
        Task { await viewModel.submitSimulatedTranscript(command) }
    }

    private func updateIdleTimer(for phase: ScenePhase) {
        UIApplication.shared.isIdleTimerDisabled = (phase == .active)
    }
}
