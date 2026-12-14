import AppIntents
import SwiftData
import SwiftUI

/// Gerenciamento de atalhos (listar, adicionar, excluir).
struct ShortcutListView: View {
    @Environment(AppEnvironment.self) private var environment
    @Query(sort: \VoiceShortcut.createdAt, order: .reverse) private var shortcuts: [VoiceShortcut]
    @State private var isPresentingAdd = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if shortcuts.isEmpty {
                    ContentUnavailableView(
                        "Nenhum atalho",
                        systemImage: "music.note.list",
                        description: Text("No Amazon Music, toque em Compartilhar › VoiceDrive Music, ou adicione um link aqui.")
                    )
                } else {
                    List {
                        ForEach(shortcuts) { shortcut in
                            row(for: shortcut)
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle("Atalhos de voz")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingAdd = true
                    } label: {
                        Label("Adicionar", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingAdd) {
                AddShortcutSheet()
            }
            .alert(
                "Erro",
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func row(for shortcut: VoiceShortcut) -> some View {
        HStack(spacing: 12) {
            Image(systemName: shortcut.kind.systemImage)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(shortcut.voiceAlias).font(.headline)
                if shortcut.title != shortcut.voiceAlias {
                    Text(shortcut.title).font(.subheadline).foregroundStyle(.secondary)
                }
                if !shortcut.alternateAliases.isEmpty {
                    Text("Também: " + shortcut.alternateAliases.joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(shortcut.canonicalURL.absoluteString)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        do {
            for index in offsets {
                try environment.repository.delete(shortcuts[index])
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        VoiceDriveShortcuts.updateAppShortcutParameters()
    }
}
