import AppIntents
import SwiftUI

@MainActor
struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase

    @State private var drivingModeViewModel: DrivingModeViewModel
    /// Recriado ao voltar ao primeiro plano para recarregar atalhos salvos pela Share Extension (outro processo).
    @State private var shortcutListToken = UUID()

    init(environment: AppEnvironment) {
        _drivingModeViewModel = State(initialValue: environment.makeDrivingModeViewModel())
    }

    var body: some View {
        TabView {
            DrivingModeView(viewModel: drivingModeViewModel)
                .tabItem { Label("Direção", systemImage: "car.fill") }

            ShortcutListView()
                .id(shortcutListToken)
                .tabItem { Label("Atalhos", systemImage: "music.note.list") }

            SettingsView()
                .tabItem { Label("Ajustes", systemImage: "gearshape") }
        }
        .task {
            VoiceDriveShortcuts.updateAppShortcutParameters()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            shortcutListToken = UUID()
            VoiceDriveShortcuts.updateAppShortcutParameters()
        }
    }
}
