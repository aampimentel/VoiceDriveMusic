import XCTest
@testable import VoiceDriveMusic

final class AmazonMusicBridgeTests: XCTestCase {
    private let brBridge = AmazonMusicBridge(region: .br)
    private let usBridge = AmazonMusicBridge(region: .us)

    func testSavedPlaylistResolvesToCanonicalURL() throws {
        let playlist = TestFixtures.candidate(["treino pesado"])
        let resolution = try brBridge.resolve("Tocar treino pesado", shortcuts: [playlist])
        XCTAssertEqual(resolution, .shortcut(id: playlist.id, url: TestFixtures.playlistURL))
        XCTAssertEqual(resolution.url.absoluteString, "https://music.amazon.com.br/user-playlists/abc123")
        XCTAssertEqual(resolution.shortcutID, playlist.id)
    }

    func testSavedAlbumResolvesEvenWithDifferentRegion() throws {
        let album = TestFixtures.candidate(["rock anos 80"], url: TestFixtures.albumURL)
        let resolution = try usBridge.resolve("Coloca rock anos 80", shortcuts: [album])
        XCTAssertEqual(resolution.url, TestFixtures.albumURL)
    }

    func testFreeCommandFallsBackToRegionalSearchBR() throws {
        let resolution = try brBridge.resolve("Tocar Legião Urbana", shortcuts: [TestFixtures.candidate(["treino pesado"])])
        XCTAssertEqual(resolution.url.absoluteString, "https://music.amazon.com.br/search/Legi%C3%A3o%20Urbana")
        guard case .search(let query, _) = resolution else {
            return XCTFail("Esperava busca")
        }
        XCTAssertEqual(query, "Legião Urbana")
        XCTAssertNil(resolution.shortcutID)
    }

    func testFreeCommandFallsBackToRegionalSearchUS() throws {
        let resolution = try usBridge.resolve("Play Daft Punk", shortcuts: [])
        XCTAssertEqual(resolution.url.absoluteString, "https://music.amazon.com/search/Daft%20Punk")
    }

    func testEncodesReservedCharacters() throws {
        let resolution = try brBridge.resolve("Tocar AC/DC & Guns N' Roses", shortcuts: [])
        XCTAssertEqual(
            resolution.url.absoluteString,
            "https://music.amazon.com.br/search/AC%2FDC%20%26%20Guns%20N%27%20Roses"
        )
        XCTAssertEqual(
            try brBridge.searchURL(for: "What? #1").absoluteString,
            "https://music.amazon.com.br/search/What%3F%20%231"
        )
        XCTAssertEqual(
            try brBridge.searchURL(for: "a+b=c;d").absoluteString,
            "https://music.amazon.com.br/search/a%2Bb%3Dc%3Bd"
        )
    }

    func testEncodesEmoji() throws {
        XCTAssertEqual(
            try brBridge.searchURL(for: "🎸 rock").absoluteString,
            "https://music.amazon.com.br/search/%F0%9F%8E%B8%20rock"
        )
    }

    func testEmptyCommandThrowsTypedError() {
        for input in ["", "   ", "tocar", "Tocar."] {
            XCTAssertThrowsError(try brBridge.resolve(input, shortcuts: [])) { error in
                XCTAssertEqual(error as? BridgeError, .emptyCommand, "input: \(input)")
            }
        }
        let empty = ParsedCommand(rawInput: "", query: "", normalizedQuery: "", hint: .none)
        XCTAssertThrowsError(try brBridge.resolve(empty, shortcuts: [])) { error in
            XCTAssertEqual(error as? BridgeError, .emptyCommand)
        }
    }

    func testEmptySearchTermThrowsInvalidURL() {
        XCTAssertThrowsError(try brBridge.searchURL(for: "  ")) { error in
            XCTAssertEqual(error as? BridgeError, .invalidURL)
        }
    }

    func testBridgeErrorsHaveMessages() {
        XCTAssertNotNil(BridgeError.emptyCommand.errorDescription)
        XCTAssertNotNil(BridgeError.invalidURL.errorDescription)
    }

    func testRegionDefaultsAndBaseURLs() {
        XCTAssertEqual(AmazonMusicRegion.defaultRegion(for: Locale(identifier: "pt_BR")), .br)
        XCTAssertEqual(AmazonMusicRegion.defaultRegion(for: Locale(identifier: "en_US")), .us)
        XCTAssertEqual(AmazonMusicRegion.defaultRegion(for: Locale(identifier: "pt_PT")), .us)
        XCTAssertEqual(AmazonMusicRegion.br.baseURL.absoluteString, "https://music.amazon.com.br")
        XCTAssertEqual(AmazonMusicRegion.us.baseURL.absoluteString, "https://music.amazon.com")
        XCTAssertFalse(AmazonMusicRegion.br.displayName.isEmpty)
        XCTAssertFalse(AmazonMusicRegion.us.displayName.isEmpty)
        XCTAssertEqual(AmazonMusicRegion.br.id, "br")
    }

    func testRegionStorePersistsSelection() throws {
        let suiteName = "RegionStoreTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = RegionStore(defaults: defaults, locale: Locale(identifier: "pt_BR"))
        XCTAssertEqual(store.region, .br)
        store.region = .us
        XCTAssertEqual(RegionStore(defaults: defaults, locale: Locale(identifier: "pt_BR")).region, .us)
    }
}
