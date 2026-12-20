import SwiftUI

@main
struct OrbApp: App {
    init() {
        BundledConfigLoader.applyIfNewer()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
    }
}
