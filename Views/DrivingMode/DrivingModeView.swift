import SwiftUI
import UIKit

/// Tela automotiva de alto contraste. Mantém a tela acesa enquanto estiver ativa em primeiro plano.
/// Não toca na sessão de áudio em repouso: os botões do volante continuam controlando o Amazon Music.
struct DrivingModeView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.scenePhase) private var scenePhase

    let viewModel: DrivingModeViewModel

    @State private var simulatedCommand = ""

    var body: some View {
        GeometryReader { proxy in
            Group {
                if proxy.size.width > proxy.size.height {
                    HStack(spacing: 24) {
                        controls
                        grid
                    }
                } else {
                    VStack(spacing: 20) {
                        controls
                        grid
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
            } else if viewModel.isListening {
                viewModel.cancelListening()
            }
        }
        .sensoryFeedback(.error, trigger: viewModel.errorFeedbackCount)
        .sensoryFeedback(.success, trigger: viewModel.successFeedbackCount)
    }

    // MARK: - Subviews

    private var controls: some View {
        VStack(spacing: 18) {
            header
            Spacer(minLength: 0)
            VoiceButtonView(isListening: viewModel.isListening, isBusy: viewModel.isBusy) {
                Task { await viewModel.toggleListening() }
            }
            status
            if viewModel.isListening {
                Button("Cancelar") { viewModel.cancelListening() }
                    .font(.title3.bold())
                    .buttonStyle(.bordered)
                    .tint(.white)
            }
            if environment.isSimulationMode {
                simulationInput
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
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
            .font(.title3.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(statusColor)
            .lineLimit(3)
            .frame(minHeight: 60)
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

    private var grid: some View {
        ShortcutGridView(
            shortcuts: viewModel.shortcuts,
            recents: viewModel.recentCommands,
            onSelectShortcut: { shortcut in Task { await viewModel.play(shortcut) } },
            onSelectRecent: { command in Task { await viewModel.replay(command) } }
        )
    }

    // MARK: - Helpers

    private var statusText: String {
        switch viewModel.state {
        case .idle:
            return "Toque no microfone e diga o que quer ouvir"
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
