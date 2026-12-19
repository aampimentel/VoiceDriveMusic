import AppIntents

/// Frases da Siri para CarPlay e uso hands-free. Todas contêm o nome do app (exigência do App Shortcuts).
/// Pedidos livres (ex.: "Tocar no Amazon Music com VoiceDrive Music") fazem a Siri perguntar o que ouvir.
struct VoiceDriveShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PlayAmazonMusicIntent(),
            phrases: [
                "Tocar \(\.$shortcut) no Amazon Music com \(.applicationName)",
                "Tocar \(\.$shortcut) no \(.applicationName)",
                "Abrir \(\.$shortcut) no \(.applicationName)",
                "Play \(\.$shortcut) on Amazon Music with \(.applicationName)",
                "Play \(\.$shortcut) on \(.applicationName)",
                "Tocar no Amazon Music com \(.applicationName)",
                "Tocar música no \(.applicationName)",
                "Pedir música ao \(.applicationName)",
                "Play on Amazon Music with \(.applicationName)",
                "Play music on \(.applicationName)",
                "Open Amazon Music with \(.applicationName)",
            ],
            shortTitle: "Tocar no Amazon Music",
            systemImageName: "music.note"
        )
    }
}
