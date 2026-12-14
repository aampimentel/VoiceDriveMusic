import AppIntents
import SwiftUI
import UIKit

/// Formulário de novo atalho. Usa `PasteButton` (não dispara o alerta de privacidade da área de transferência)
/// e `UIPasteboard.hasURLs` apenas para sinalizar que há um link disponível.
struct AddShortcutSheet: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var linkText = ""
    @State private var title = ""
    @State private var voiceAlias = ""
    @State private var alternateAliasesText = ""
    @State private var errorMessage: String?
    @State private var clipboardHasURL = false

    private let validator = ShareURLValidator()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://music.amazon.com.br/…", text: $linkText, axis: .vertical)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    PasteButton(payloadType: String.self) { strings in
                        guard let first = strings.first else { return }
                        Task { @MainActor in
                            linkText = first
                            errorMessage = nil
                        }
                    }
                    if clipboardHasURL && linkText.isEmpty {
                        Label("Há um link na área de transferência — toque em Colar.", systemImage: "doc.on.clipboard")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Link do Amazon Music")
                } footer: {
                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }

                Section("Apelido de voz") {
                    TextField("ex.: treino pesado", text: $voiceAlias)
                        .textInputAutocapitalization(.never)
                    TextField("Título (opcional)", text: $title)
                }

                Section {
                    TextField("ex.: academia, malhação", text: $alternateAliasesText)
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("Apelidos alternativos")
                } footer: {
                    Text("Separe por vírgula. Diga \"tocar <apelido>\" no Modo Direção ou para a Siri.")
                }
            }
            .navigationTitle("Novo atalho")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar", action: save)
                        .disabled(linkText.isEmpty || voiceAlias.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                clipboardHasURL = UIPasteboard.general.hasURLs
            }
        }
    }

    private func save() {
        switch validator.validate(linkText) {
        case .failure(let error):
            errorMessage = error.errorDescription
        case .success(let url):
            do {
                try environment.repository.addShortcut(
                    title: title,
                    voiceAlias: voiceAlias,
                    alternateAliases: AliasListParser.parse(alternateAliasesText),
                    url: url
                )
                VoiceDriveShortcuts.updateAppShortcutParameters()
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
