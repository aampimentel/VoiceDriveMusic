import AppIntents

/// Frases da Siri para CarPlay e uso hands-free. Todas contêm o nome do app (exigência do App Shortcuts).
/// Evita verbos de mídia ("tocar"/"play"/"música") e o nome do app de destino para que o domínio de Mídia da Siri
/// não sequestre o comando antes de executar o VoiceDrive.
struct VoiceDriveShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PlayAmazonMusicIntent(),
            phrases: [
                "Pedir no \(.applicationName)",
                "Chamar \(.applicationName)",
                "Abrir som no \(.applicationName)",
                "Ask \(.applicationName)",
                "Launch \(.applicationName)",
                "Abrir \(\.$shortcut) no \(.applicationName)",
                "Chamar \(\.$shortcut) no \(.applicationName)",
                "Open \(\.$shortcut) in \(.applicationName)",
            ],
            shortTitle: "Pedir no VoiceDrive",
            systemImageName: "music.note"
        )
    }
}
