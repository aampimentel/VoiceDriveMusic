import XCTest
@testable import VoiceDriveMusic

final class ShareURLValidatorTests: XCTestCase {
    private let validator = ShareURLValidator()

    func testAcceptsAllSupportedAmazonMusicDomains() throws {
        let domains = [
            "music.amazon.com",
            "music.amazon.com.br",
            "music.amazon.co.uk",
            "music.amazon.de",
            "music.amazon.es",
            "music.amazon.fr",
            "music.amazon.it",
            "music.amazon.ca",
            "music.amazon.co.jp",
        ]

        for domain in domains {
            let input = "https://\(domain)/user-playlists/pl12345"
            let url = try validator.validate(input).get()
            XCTAssertEqual(url.absoluteString, input, "Falhou para domínio \(domain)")
        }
    }

    func testPromotesHTTPToHTTPSAndLowercasesHost() throws {
        let url = try validator.validate("http://MUSIC.AMAZON.COM.BR/albums/B00123").get()
        XCTAssertEqual(url.absoluteString, "https://music.amazon.com.br/albums/B00123")
    }

    func testStripsTrackingParametersAndPreservesTrackAsin() throws {
        let dirty = "https://music.amazon.com.br/albums/B00ALBUM?marketplaceId=ART4WZ8MWBX2Y&musicTerritory=BR&ref=dm_sh_abc&do=play&trackAsin=B00TRACK#section"
        let clean = try validator.validate(dirty).get()
        XCTAssertEqual(clean.absoluteString, "https://music.amazon.com.br/albums/B00ALBUM?trackAsin=B00TRACK")
    }

    func testRemovesQueryEntirelyWhenOnlyTrackingParamsExist() throws {
        let dirty = "https://music.amazon.com/user-playlists/xyz987?ref_=dm_sh_123&do=play"
        let clean = try validator.validate(dirty).get()
        XCTAssertEqual(clean.absoluteString, "https://music.amazon.com/user-playlists/xyz987")
    }

    func testExtractsAmazonMusicURLFromSharedText() throws {
        let shareSheetText = """
        Confira minha playlist "Treino Pesado" no Amazon Music!
        https://music.amazon.com.br/user-playlists/f83a9b1c?ref=dm_sh_test
        """
        let clean = try validator.validate(shareSheetText).get()
        XCTAssertEqual(clean.absoluteString, "https://music.amazon.com.br/user-playlists/f83a9b1c")
    }

    func testPrefersAmazonMusicURLWhenTextContainsMultipleLinks() throws {
        let text = "Veja https://example.com/info e ouça https://music.amazon.com.br/artists/B00ARTIST"
        let clean = try validator.validate(text).get()
        XCTAssertEqual(clean.absoluteString, "https://music.amazon.com.br/artists/B00ARTIST")
    }

    func testRejectsExternalDomainsRootPathAndInvalidInputs() {
        let invalidInputs = [
            "",
            "   ",
            "apenas texto sem link",
            "https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M",
            "https://youtube.com/watch?v=dQw4w9WgXcQ",
            "https://www.amazon.com.br/dp/B08N5WRWNW",
            "amznmp3://play/123",
            "ftp://music.amazon.com.br/albums/B001",
            "https://music.amazon.com.br/",
            "https://music.amazon.com",
        ]

        for input in invalidInputs {
            let result = validator.validate(input)
            XCTAssertEqual(
                result,
                .failure(.invalidLink),
                "Esperava rejeição para entrada: \(input)"
            )
        }

        XCTAssertEqual(
            ShareURLValidationError.invalidLink.errorDescription,
            "Link inválido. Compartilhe um link do Amazon Music (music.amazon.*)."
        )
    }
}
