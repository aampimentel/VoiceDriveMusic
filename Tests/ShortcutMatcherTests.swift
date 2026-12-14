import XCTest
@testable import VoiceDriveMusic

final class ShortcutMatcherTests: XCTestCase {
    private let matcher = ShortcutMatcher()

    func testExactMatchIsCaseAndAccentInsensitive() {
        let target = TestFixtures.candidate(["Treino Pesado"])
        let other = TestFixtures.candidate(["Relaxar"], url: TestFixtures.albumURL)
        let result = matcher.match(TestFixtures.command("tocar TREINO pesado"), in: [other, target])
        XCTAssertEqual(result?.id, target.id)

        let accented = TestFixtures.candidate(["Músicas de Ação"])
        XCTAssertEqual(matcher.match(TestFixtures.command("tocar musicas de acao"), in: [accented])?.id, accented.id)
    }

    func testMatchesAlternateAliases() {
        let target = TestFixtures.candidate(["rock anos 80", "rock oitenta"], url: TestFixtures.albumURL)
        XCTAssertEqual(matcher.match(TestFixtures.command("coloca rock oitenta"), in: [target])?.id, target.id)
    }

    func testFuzzyMatchAboveThreshold() {
        let target = TestFixtures.candidate(["treino pesado"])
        XCTAssertEqual(matcher.match(TestFixtures.command("tocar treino pesada"), in: [target])?.id, target.id)
    }

    func testFuzzyBoundaryAtExactlyEightyPercentMatches() {
        XCTAssertEqual(ShortcutMatcher.similarity("abcde", "abcdx"), 0.8, accuracy: 1e-9)
        let target = TestFixtures.candidate(["abcde"])
        XCTAssertEqual(matcher.match(TestFixtures.command("abcdx"), in: [target])?.id, target.id)
    }

    func testRejectsBelowThreshold() {
        XCTAssertEqual(ShortcutMatcher.similarity("abcde", "abcxy"), 0.6, accuracy: 1e-9)
        let target = TestFixtures.candidate(["abcde"])
        XCTAssertNil(matcher.match(TestFixtures.command("abcxy"), in: [target]))

        let playlist = TestFixtures.candidate(["treino pesado"])
        XCTAssertNil(matcher.match(TestFixtures.command("tocar trem bala"), in: [playlist]))
    }

    func testTieBreakPrefersMostRecentlyPlayed() {
        let old = TestFixtures.candidate(["favoritas"], lastPlayedAt: Date(timeIntervalSince1970: 1_000))
        let recent = TestFixtures.candidate(["favoritas"], lastPlayedAt: Date(timeIntervalSince1970: 2_000))
        let never = TestFixtures.candidate(["favoritas"], lastPlayedAt: nil)
        XCTAssertEqual(matcher.match(TestFixtures.command("favoritas"), in: [old, never, recent])?.id, recent.id)
        XCTAssertEqual(matcher.match(TestFixtures.command("favoritas"), in: [never, old])?.id, old.id)
    }

    func testTieBreakIsDeterministicWithoutDates() {
        let first = TestFixtures.candidate(["favoritas"], id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!)
        let second = TestFixtures.candidate(["favoritas"], id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!)
        XCTAssertEqual(matcher.match(TestFixtures.command("favoritas"), in: [second, first])?.id, first.id)
        XCTAssertEqual(matcher.match(TestFixtures.command("favoritas"), in: [first, second])?.id, first.id)
    }

    func testFuzzyTieBreakPrefersHigherScoreThenRecency() {
        // "treino pesada" → "treino pesado": 1 edição / 13 ≈ 0,923; → "treino pesados": 2 / 14 ≈ 0,857.
        let close = TestFixtures.candidate(["treino pesado"])
        let farther = TestFixtures.candidate(["treino pesados"], lastPlayedAt: Date())
        XCTAssertEqual(matcher.match(TestFixtures.command("treino pesada"), in: [farther, close])?.id, close.id)
    }

    func testUnambiguousPrefixMatches() {
        let target = TestFixtures.candidate(["treino pesado"])
        let other = TestFixtures.candidate(["relaxar no domingo"])
        XCTAssertEqual(matcher.match(TestFixtures.command("tocar treino"), in: [target, other])?.id, target.id)
    }

    func testAmbiguousOrShortPrefixDoesNotMatch() {
        let first = TestFixtures.candidate(["treino pesado"])
        let second = TestFixtures.candidate(["treino leve"])
        XCTAssertNil(matcher.match(TestFixtures.command("tocar treino"), in: [first, second]))

        let rock = TestFixtures.candidate(["pop nacional"])
        XCTAssertNil(matcher.match(TestFixtures.command("pop"), in: [rock]))
    }

    func testEmptyCommandOrNoCandidatesReturnsNil() {
        let empty = ParsedCommand(rawInput: "", query: "", normalizedQuery: "", hint: .none)
        XCTAssertNil(matcher.match(empty, in: [TestFixtures.candidate(["x"])]))
        XCTAssertNil(matcher.match(TestFixtures.command("tocar algo"), in: []))
    }

    func testLevenshteinDistance() {
        XCTAssertEqual(ShortcutMatcher.levenshtein("kitten", "sitting"), 3)
        XCTAssertEqual(ShortcutMatcher.levenshtein("", "abc"), 3)
        XCTAssertEqual(ShortcutMatcher.levenshtein("abc", ""), 3)
        XCTAssertEqual(ShortcutMatcher.levenshtein("same", "same"), 0)
        XCTAssertEqual(ShortcutMatcher.similarity("", ""), 1)
    }
}
