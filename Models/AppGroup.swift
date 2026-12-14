import Foundation

/// Identificadores compartilhados entre o app principal e a Share Extension.
enum AppGroup {
    static let identifier = "group.com.voicedrivemusic.shared"

    /// `UserDefaults` do App Group (cai para `.standard` se o grupo não estiver disponível, ex.: build sem assinatura).
    static var userDefaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
    }

    /// Diretório do App Group; `nil` quando o entitlement não está ativo (ex.: build de simulador sem assinatura).
    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }
}
