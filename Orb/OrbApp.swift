import SwiftUI

@main
struct OrbApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
    }
}
