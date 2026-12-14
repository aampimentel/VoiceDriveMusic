import SwiftUI

@main
struct VoiceDriveMusicApp: App {
    @State private var environment: AppEnvironment

    init() {
        _environment = State(initialValue: AppEnvironment.live())
    }

    var body: some Scene {
        WindowGroup {
            RootView(environment: environment)
                .environment(environment)
        }
        .modelContainer(environment.modelContainer)
    }
}
