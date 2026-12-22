import SwiftUI

@main
struct OrbApp: App {
    init() {
        BundledConfigLoader.applyIfNewer()
        KeychainStore.allowBackgroundRead()
        OrbNotifications.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
        .backgroundTask(.appRefresh(OrbNotifications.refreshTaskID)) {
            OrbNotifications.scheduleRefresh()
            await OrbNotifications.checkMailbox()
        }
    }
}
