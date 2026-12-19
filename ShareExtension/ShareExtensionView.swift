import SwiftUI

struct ShareExtensionView: View {
    @Bindable var model: ShareExtensionModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Link") {
                    if let url = model.detectedURL {
                        Label(url.absoluteString, systemImage: "checkmark.seal.fill")
                            .font(.footnote.monospaced())
                            .foregroundStyle(.green)
                            .lineLimit(3)
                    } else if model.hasReceivedContent || model.errorMessage != nil {
                        Text(model.errorMessage ?? ShareURLValidationError.invalidLink.errorDescription ?? "")
                            .foregroundStyle(.red)
                    } else {
                        ProgressView("Lendo conteúdo compartilhado…")
                    }
                }

                Section {
                    TextField("ex.: treino pesado", text: $model.voiceAlias)
                        .textInputAutocapitalization(.never)
                    TextField("Título", text: $model.title)
                } header: {
                    Text("Apelido de voz")
                } footer: {
                    Text("Depois diga à Siri: \"abrir \(model.voiceAlias.isEmpty ? "<apelido>" : model.voiceAlias) no VoiceDrive\".")
                }

                Section("Apelidos alternativos (opcional)") {
                    TextField("Separados por vírgula", text: $model.alternateAliasesText)
                        .textInputAutocapitalization(.never)
                }

                if model.detectedURL != nil, let error = model.errorMessage {
                    Section {
                        Text(error).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("VoiceDrive Music")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { model.cancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") { model.save() }
                        .disabled(!model.canSave)
                }
            }
        }
    }
}
