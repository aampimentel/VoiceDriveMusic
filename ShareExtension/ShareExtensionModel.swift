import Foundation
import Observation

/// Estado da Share Extension: recebe texto/URL do Share Sheet e salva um `VoiceShortcut` no App Group.
@MainActor
@Observable
final class ShareExtensionModel {
    var sharedText = ""
    var detectedURL: URL?
    var title = ""
    var voiceAlias = ""
    var alternateAliasesText = ""
    var errorMessage: String?
    private(set) var isSaved = false
    private(set) var hasReceivedContent = false

    @ObservationIgnored var onFinish: (@MainActor (Bool) -> Void)?
    @ObservationIgnored private let validator = ShareURLValidator()
    @ObservationIgnored private let makeRepository: @MainActor () -> ShortcutRepositoryProtocol

    init(makeRepository: @escaping @MainActor () -> ShortcutRepositoryProtocol = {
        ShortcutRepository(container: SharedModelContainer.shared)
    }) {
        self.makeRepository = makeRepository
    }

    var canSave: Bool {
        detectedURL != nil && !voiceAlias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Pode ser chamado várias vezes (o Amazon Music costuma enviar texto + URL separados).
    func ingest(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        hasReceivedContent = true
        sharedText = sharedText.isEmpty ? trimmed : sharedText + "\n" + trimmed

        switch validator.validate(sharedText) {
        case .success(let url):
            detectedURL = url
            errorMessage = nil
        case .failure(let error):
            if detectedURL == nil {
                errorMessage = error.errorDescription
            }
        }

        let suggestion = Self.suggestedTitle(from: trimmed)
        if title.isEmpty, !suggestion.isEmpty {
            title = suggestion
        }
        if voiceAlias.isEmpty, !title.isEmpty {
            voiceAlias = title.lowercased()
        }
    }

    /// Chamado quando nenhum item utilizável chegou.
    func markNoContent() {
        guard !hasReceivedContent else { return }
        errorMessage = ShareURLValidationError.invalidLink.errorDescription
    }

    func save() {
        guard let url = detectedURL else {
            errorMessage = ShareURLValidationError.invalidLink.errorDescription
            return
        }
        do {
            try makeRepository().addShortcut(
                title: title,
                voiceAlias: voiceAlias,
                alternateAliases: AliasListParser.parse(alternateAliasesText),
                url: url
            )
            isSaved = true
            onFinish?(true)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func cancel() {
        onFinish?(false)
    }

    /// Remove URLs e chamadas genéricas ("Ouça … no Amazon Music") do texto compartilhado.
    static func suggestedTitle(from text: String) -> String {
        var result = text
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            let range = NSRange(result.startIndex..., in: result)
            for match in detector.matches(in: result, options: [], range: range).reversed() {
                if let swiftRange = Range(match.range, in: result) {
                    result.removeSubrange(swiftRange)
                }
            }
        }
        let noise = [
            "no amazon music", "on amazon music", "in amazon music", "amazon music",
            "ouça", "ouca", "confira", "escute", "listen to", "check out",
        ]
        for phrase in noise {
            result = result.replacingOccurrences(of: phrase, with: "", options: [.caseInsensitive, .diacriticInsensitive])
        }
        let trimSet = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ":-–—\"“”'!.,"))
        return result
            .trimmingCharacters(in: trimSet)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
