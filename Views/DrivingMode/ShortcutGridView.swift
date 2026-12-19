import SwiftUI

/// Grade de atalhos grandes (≥ 80 pt) + histórico recente.
struct ShortcutGridView: View {
    static let tileHeight: CGFloat = 88

    let shortcuts: [ShortcutCandidate]
    let recents: [RecentCommand]
    let onSelectShortcut: (ShortcutCandidate) -> Void
    let onSelectRecent: (RecentCommand) -> Void
    var embedsScrollView: Bool = true

    private let columns = [GridItem(.adaptive(minimum: 160), spacing: 12)]

    var body: some View {
        if embedsScrollView {
            ScrollView {
                content
            }
        } else {
            content
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Atalhos")
                .font(.title2.bold())
                .foregroundStyle(.white)

            if shortcuts.isEmpty {
                Text("Nenhum atalho ainda. Compartilhe uma playlist do Amazon Music com o VoiceDrive ou adicione na aba Atalhos.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(shortcuts) { shortcut in
                        Button {
                            onSelectShortcut(shortcut)
                        } label: {
                            tile(for: shortcut)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !recents.isEmpty {
                Text("Recentes")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .padding(.top, 8)
                ForEach(recents) { command in
                    Button {
                        onSelectRecent(command)
                    } label: {
                        recentRow(for: command)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tile(for shortcut: ShortcutCandidate) -> some View {
        HStack(spacing: 12) {
            Image(systemName: shortcut.kind.systemImage)
                .font(.title)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(shortcut.primaryAlias)
                    .font(.title3.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(shortcut.kind.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: Self.tileHeight)
        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Tocar \(shortcut.primaryAlias)")
    }

    private func recentRow(for command: RecentCommand) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(command.rawTranscript)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(command.source.displayName) · \(command.executedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 60)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }
}
