import Foundation
import Observation
import UIKit

/// Abstração da abertura de URLs (testes usam `MockURLOpener`).
@MainActor
protocol URLOpening: AnyObject {
    @discardableResult
    func open(_ url: URL) async -> Bool
}

/// Produção: entrega o Universal Link ao iOS, que abre o app Amazon Music (ou o Safari, se ausente).
@MainActor
final class SystemURLOpener: URLOpening {
    init() {}

    @discardableResult
    func open(_ url: URL) async -> Bool {
        await UIApplication.shared.open(url, options: [:])
    }
}

/// Registro dos links "abertos" no modo de simulação (exibido em Ajustes › Diagnóstico).
@MainActor
@Observable
final class SimulationLog {
    struct Entry: Identifiable, Equatable {
        let id: UUID
        let url: URL
        let date: Date
    }

    static let maxEntries = 50

    private(set) var entries: [Entry] = []

    init() {}

    func append(_ url: URL, at date: Date = Date()) {
        entries.insert(Entry(id: UUID(), url: url, date: date), at: 0)
        if entries.count > Self.maxEntries {
            entries.removeLast(entries.count - Self.maxEntries)
        }
    }

    func clear() {
        entries.removeAll()
    }
}

/// Simulação: não sai do app, apenas registra o link no `SimulationLog`.
@MainActor
final class SimulatedURLOpener: URLOpening {
    let log: SimulationLog

    init(log: SimulationLog) {
        self.log = log
    }

    @discardableResult
    func open(_ url: URL) async -> Bool {
        log.append(url)
        return true
    }
}

/// Encaminha para o opener real ou simulado conforme o modo de simulação.
@MainActor
final class ModeAwareURLOpener: URLOpening {
    private let system: URLOpening
    private let simulated: URLOpening
    var isSimulationMode: Bool

    init(system: URLOpening, simulated: URLOpening, isSimulationMode: Bool) {
        self.system = system
        self.simulated = simulated
        self.isSimulationMode = isSimulationMode
    }

    @discardableResult
    func open(_ url: URL) async -> Bool {
        if isSimulationMode {
            return await simulated.open(url)
        }
        return await system.open(url)
    }
}
