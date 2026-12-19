import XCTest
@testable import VoiceDriveMusic

final class CommandParserTests: XCTestCase {
    private let parser = CommandParser()

    func testRemovesPortugueseVerbAndPreservesAccentsForSearch() {
        let command = TestFixtures.command("Tocar Legião Urbana")
        XCTAssertEqual(command.query, "Legião Urbana")
        XCTAssertEqual(command.normalizedQuery, "legiao urbana")
        XCTAssertEqual(command.hint, .none)
        XCTAssertEqual(command.rawInput, "Tocar Legião Urbana")
    }

    func testRemovesLongestMultiWordVerbFirst() {
        XCTAssertEqual(TestFixtures.command("Coloca pra tocar Skank").query, "Skank")
        XCTAssertEqual(TestFixtures.command("coloca para tocar Skank").query, "Skank")
        XCTAssertEqual(TestFixtures.command("Quero ouvir Djavan").query, "Djavan")
        XCTAssertEqual(TestFixtures.command("coloca Djavan").query, "Djavan")
    }

    func testRemovesEnglishVerbs() {
        XCTAssertEqual(TestFixtures.command("Play Daft Punk").query, "Daft Punk")
        XCTAssertEqual(TestFixtures.command("listen to The Beatles").query, "The Beatles")
        XCTAssertEqual(TestFixtures.command("open Chill Mix").query, "Chill Mix")
    }

    func testExtractsPlaylistHint() {
        let command = TestFixtures.command("quero ouvir minha playlist treino")
        XCTAssertEqual(command.hint, .playlist)
        XCTAssertEqual(command.query, "treino")
        XCTAssertEqual(command.normalizedQuery, "treino")
    }

    func testExtractsHintWithoutVerb() {
        let command = TestFixtures.command("minha playlist treino")
        XCTAssertEqual(command.hint, .playlist)
        XCTAssertEqual(command.query, "treino")
    }

    func testExtractsAlbumHintWithAccent() {
        let command = TestFixtures.command("Coloca pra tocar o álbum Acústico MTV")
        XCTAssertEqual(command.hint, .album)
        XCTAssertEqual(command.query, "Acústico MTV")
        XCTAssertEqual(command.normalizedQuery, "acustico mtv")
    }

    func testExtractsArtistHint() {
        let command = TestFixtures.command("tocar o artista Gilberto Gil")
        XCTAssertEqual(command.hint, .artist)
        XCTAssertEqual(command.query, "Gilberto Gil")
    }

    func testCollapsesWhitespaceAndTrimsPunctuation() {
        XCTAssertEqual(TestFixtures.command("  Toca    AC/DC  ").query, "AC/DC")
        XCTAssertEqual(TestFixtures.command("Tocar Coldplay.").query, "Coldplay")
        XCTAssertEqual(TestFixtures.command("Tocar\tTítãs\n").query, "Títãs")
    }

    func testKeepsSpecialCharactersInsideQuery() {
        let command = TestFixtures.command("Tocar AC/DC & Guns N' Roses")
        XCTAssertEqual(command.query, "AC/DC & Guns N' Roses")
        XCTAssertEqual(command.normalizedQuery, "ac/dc & guns n' roses")
    }

    func testDoesNotStripPartialWordMatches() {
        let command = TestFixtures.command("Tocador de Viola")
        XCTAssertEqual(command.query, "Tocador de Viola")
    }

    func testOnlyStripsOneVerb() {
        XCTAssertEqual(TestFixtures.command("tocar play").query, "play")
    }

    func testEmptyInputsReturnEmpty() {
        XCTAssertEqual(parser.parse(""), .empty)
        XCTAssertEqual(parser.parse("   "), .empty)
        XCTAssertEqual(parser.parse("tocar"), .empty)
        XCTAssertEqual(parser.parse("Tocar."), .empty)
        XCTAssertEqual(parser.parse("tocar minha playlist"), .empty)
        XCTAssertEqual(parser.parse("..."), .empty)
    }

    func testNormalizeFoldsCaseAccentsAndSpaces() {
        XCTAssertEqual(CommandParser.normalize("  Álbum   AÇÃO  "), "album acao")
        XCTAssertEqual(CommandParser.normalize("Treino Pesado"), "treino pesado")
        XCTAssertEqual(CommandParser.normalize(""), "")
    }

    func testDecomposedUnicodeIsPrecomposed() {
        let decomposed = "Tocar Legia\u{0303}o Urbana"
        let command = TestFixtures.command(decomposed)
        XCTAssertEqual(command.query, "Legião Urbana")
        XCTAssertEqual(Array(command.query.unicodeScalars).count, Array("Legião Urbana".unicodeScalars).count)
    }

    func testStripsTrailingAmazonMusicSuffixesEnglish() {
        let coldplay = TestFixtures.command("Play Coldplay on Amazon Music")
        XCTAssertEqual(coldplay.query, "Coldplay")
        XCTAssertEqual(coldplay.normalizedQuery, "coldplay")

        XCTAssertEqual(TestFixtures.command("Play Daft Punk in Amazon Music").query, "Daft Punk")
        XCTAssertEqual(TestFixtures.command("Play The Beatles with Amazon Music").query, "The Beatles")
        XCTAssertEqual(TestFixtures.command("Play Chill Mix via Amazon Music.").query, "Chill Mix")
    }

    func testStripsTrailingAmazonMusicSuffixesPortuguese() {
        let treino = TestFixtures.command("Tocar treino pesado no Amazon Music")
        XCTAssertEqual(treino.query, "treino pesado")
        XCTAssertEqual(treino.normalizedQuery, "treino pesado")

        let legiao = TestFixtures.command("Tocar Legião Urbana na Amazon Music.")
        XCTAssertEqual(legiao.query, "Legião Urbana")
        XCTAssertEqual(legiao.normalizedQuery, "legiao urbana")

        XCTAssertEqual(TestFixtures.command("Ouvir Djavan pelo Amazon Music").query, "Djavan")

        let playlist = TestFixtures.command("Abrir minha playlist treino com Amazon Music")
        XCTAssertEqual(playlist.query, "treino")
        XCTAssertEqual(playlist.hint, .playlist)
    }

    func testVerbAndAmazonMusicSuffixOnlyReturnsEmpty() {
        XCTAssertEqual(parser.parse("play on amazon music"), .empty)
        XCTAssertEqual(parser.parse("tocar no amazon music"), .empty)
        XCTAssertEqual(parser.parse("Tocar na Amazon Music."), .empty)
        XCTAssertEqual(parser.parse("open with amazon music"), .empty)
        XCTAssertEqual(parser.parse("no amazon music"), .empty)
    }

    func testDoesNotStripPartialWordBeforeAmazonMusicSuffix() {
        let command = TestFixtures.command("Play piano amazon music")
        XCTAssertEqual(command.query, "piano amazon music")
    }
}
