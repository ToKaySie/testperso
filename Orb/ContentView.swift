import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("orbTheme") private var orbTheme: String = LaunchOptions.themeInitial

    @State private var selectedTab = LaunchOptions.initialTab
    @StateObject private var planningStore = OrbPlanningStore()
    @StateObject private var vaultStore = OrbVaultStore()

    var body: some View {
        TabView(selection: $selectedTab) {
            ChatView()
                .tabItem { Label("Messages", systemImage: "message.fill") }
                .tag(0)
            PlanningView(store: planningStore)
                .tabItem { Label("Planification", systemImage: "calendar") }
                .tag(1)
            VaultView(store: vaultStore)
                .tabItem { Label("Vault", systemImage: "lock.fill") }
                .tag(2)
        }
        .tint(Color.orbText)
        .preferredColorScheme(orbTheme == "sombre" ? .dark : .light)
        .onAppear {
            if let forcedTheme = LaunchOptions.forcedTheme {
                orbTheme = forcedTheme
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: OrbNotifications.openMessages)) { _ in
            selectedTab = 0
        }
        .task { await planningStore.startSyncLoop() }
        .task { await vaultStore.startSyncLoop() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                OrbNotifications.scheduleRefresh()
                OrbNotifications.shared.watchAfterLeaving()
            }
            if phase == .active {
                OrbNotifications.shared.becameActive()
                Task { await planningStore.syncNow() }
                Task { await vaultStore.syncNow() }
            }
        }
    }
}
