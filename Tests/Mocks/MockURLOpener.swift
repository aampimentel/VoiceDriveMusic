import Foundation
@testable import VoiceDriveMusic

@MainActor
final class MockURLOpener: URLOpening {
    var result = true
    private(set) var openedURLs: [URL] = []

    @discardableResult
    func open(_ url: URL) async -> Bool {
        openedURLs.append(url)
        return result
    }
}
