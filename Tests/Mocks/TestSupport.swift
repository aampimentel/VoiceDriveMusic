import Foundation
import SwiftData
import XCTest
@testable import VoiceDriveMusic

enum TestFixtures {
    static let playlistURL = URL(string: "https://music.amazon.com.br/user-playlists/abc123")!
    static let albumURL = URL(string: "https://music.amazon.com.br/albums/B000TEST01")!
    static let artistURL = URL(string: "https://music.amazon.com/artists/B000ARTIST")!

    static func candidate(
        _ aliases: [String],
        url: URL = playlistURL,
        lastPlayedAt: Date? = nil,
        id: UUID = UUID()
    ) -> ShortcutCandidate {
        ShortcutCandidate(
            id: id,
            title: aliases.first ?? "",
            aliases: aliases,
            url: url,
            kind: ShortcutKind.infer(from: url),
            lastPlayedAt: lastPlayedAt
        )
    }

    static func command(_ raw: String, file: StaticString = #filePath, line: UInt = #line) -> ParsedCommand {
        guard case .command(let command) = CommandParser().parse(raw) else {
            XCTFail("Esperava comando válido para \"\(raw)\"", file: file, line: line)
            return ParsedCommand(rawInput: raw, query: "", normalizedQuery: "", hint: .none)
        }
        return command
    }

    /// Container em memória + repositório. Mantenha o container vivo durante o teste.
    @MainActor
    static func makeRepository() throws -> (ModelContainer, ShortcutRepository) {
        let container = try ModelContainerFactory.makeInMemory()
        return (container, ShortcutRepository(container: container))
    }
}

extension XCTestCase {
    /// Cede o MainActor até a condição ser verdadeira (para Tasks iniciadas no teste).
    @MainActor
    func waitUntil(
        _ condition: @MainActor () -> Bool,
        maxYields: Int = 1_000,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        for _ in 0..<maxYields {
            if condition() { return }
            await Task.yield()
        }
        XCTFail("Condição não satisfeita após \(maxYields) iterações", file: file, line: line)
    }
}
