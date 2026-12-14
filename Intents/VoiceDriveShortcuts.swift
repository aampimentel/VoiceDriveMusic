import AppIntents

/// Frases da Siri. Todas contêm o nome do app (exigência do App Shortcuts).
/// Pedidos livres ("Tocar música no VoiceDrive") fazem a Siri perguntar "O que você quer ouvir?".
struct VoiceDriveShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PlayAmazonMusicIntent(),
            phrases: [
                "Tocar \(\.$shortcut) no \(.applicationName)",
                "Abrir \(\.$shortcut) no \(.applicationName)",
                "Play \(\.$shortcut) on \(.applicationName)",
                "Tocar música no \(.applicationName)",
                "Pedir música ao \(.applicationName)",
                "Play music on \(.applicationName)",
            ],
            shortTitle: "Tocar música",
            systemImageName: "music.note"
        )
    }
}
