import SwiftUI

struct SettingsView: View {
    static let disclaimer = """
    O VoiceDrive Music é um app independente e não é afiliado, patrocinado nem endossado pela Amazon ou pela Apple. \
    Amazon Music é marca da Amazon.com, Inc. ou de suas afiliadas. O VoiceDrive apenas abre links públicos do \
    Amazon Music; a reprodução acontece no app oficial.
    """

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var environment = environment
        NavigationStack {
            Form {
                Section {
                    Picker("Região", selection: $environment.region) {
                        ForEach(AmazonMusicRegion.allCases) { region in
                            Text(region.displayName).tag(region)
                        }
                    }
                } header: {
                    Text("Amazon Music")
                } footer: {
                    Text("Domínio usado nas buscas por voz. Atalhos salvos sempre abrem o link original.")
                }

                Section {
                    Toggle("Modo de simulação", isOn: $environment.isSimulationMode)
                    NavigationLink("Diagnóstico") {
                        DiagnosticsView()
                    }
                } header: {
                    Text("Desenvolvimento")
                } footer: {
                    Text("Na simulação os links são registrados no Diagnóstico em vez de abrir o Amazon Music, e o Modo Direção aceita comandos digitados.")
                }

                Section("Sobre") {
                    Text(Self.disclaimer)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Ajustes")
        }
    }
}
