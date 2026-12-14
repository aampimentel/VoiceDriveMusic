import AppIntents
import Foundation

/// Intent encadeado (`OpensIntent`) compatível com iOS 17.0+ que entrega o Universal Link ao sistema.
/// Não aparece como ação separada no app Atalhos (`isDiscoverable = false`).
struct OpenAmazonMusicURLIntent: AppIntent {
    static let title: LocalizedStringResource = "Abrir link do Amazon Music"
    static let openAppWhenRun: Bool = true
    static let isDiscoverable: Bool = false

    @MainActor
    static var makeOpener: @MainActor () -> URLOpening = {
        SystemURLOpener()
    }

    @Parameter(title: "Link")
    var url: URL

    init() {}

    init(url: URL) {
        self.url = url
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        _ = await Self.makeOpener().open(url)
        return .result()
    }
}
