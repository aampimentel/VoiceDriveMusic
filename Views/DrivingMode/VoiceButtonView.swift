import SwiftUI

/// Botão de microfone gigante (≥ 120 pt) para uso no suporte do carro.
struct VoiceButtonView: View {
    static let diameter: CGFloat = 148

    let isListening: Bool
    let isBusy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(isListening ? Color.red : Color.accentColor)
                    .frame(width: Self.diameter, height: Self.diameter)
                    .shadow(color: (isListening ? Color.red : Color.accentColor).opacity(0.6), radius: isListening ? 24 : 8)
                if isBusy {
                    ProgressView()
                        .controlSize(.large)
                        .tint(.white)
                } else {
                    Image(systemName: isListening ? "stop.fill" : "mic.fill")
                        .font(.system(size: 60, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .scaleEffect(isListening ? 1.06 : 1)
            .animation(.easeInOut(duration: 0.25), value: isListening)
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .accessibilityLabel(isListening ? "Parar de ouvir" : "Falar um comando")
        .accessibilityHint("Ex.: tocar treino pesado")
    }
}
