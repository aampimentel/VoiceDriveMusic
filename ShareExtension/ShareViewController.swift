import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Ponto de entrada da Share Extension (NSExtensionPrincipalClass = ShareViewController).
@objc(ShareViewController)
final class ShareViewController: UIViewController {
    private let model = ShareExtensionModel()
    private var pendingProviders = 0

    override func viewDidLoad() {
        super.viewDidLoad()

        model.onFinish = { [weak self] saved in
            self?.finish(saved: saved)
        }

        let host = UIHostingController(rootView: ShareExtensionView(model: model))
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)

        loadSharedContent()
    }

    private func loadSharedContent() {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []

        for text in items.compactMap({ $0.attributedContentText?.string }) {
            model.ingest(text: text)
        }

        let providers = items.flatMap { $0.attachments ?? [] }
        guard !providers.isEmpty else {
            model.markNoContent()
            return
        }

        pendingProviders = providers.count
        for provider in providers {
            Self.loadText(from: provider) { [weak self] text in
                DispatchQueue.main.async {
                    self?.providerDidLoad(text)
                }
            }
        }
    }

    private func providerDidLoad(_ text: String?) {
        if let text {
            model.ingest(text: text)
        }
        pendingProviders -= 1
        if pendingProviders == 0 {
            model.markNoContent()
        }
    }

    private func finish(saved: Bool) {
        if saved {
            extensionContext?.completeRequest(returningItems: nil)
        } else {
            extensionContext?.cancelRequest(withError: NSError(domain: NSCocoaErrorDomain, code: NSUserCancelledError))
        }
    }

    /// Carrega URL ou texto do provider. Executado fora do MainActor (callbacks em fila de background).
    nonisolated private static func loadText(from provider: NSItemProvider, completion: @escaping (String?) -> Void) {
        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                completion(url?.absoluteString)
            }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            _ = provider.loadObject(ofClass: String.self) { text, _ in
                completion(text)
            }
        } else {
            completion(nil)
        }
    }
}
