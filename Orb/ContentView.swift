import SwiftUI

struct ContentView: View {
    @State private var selectedTab = LaunchOptions.initialTab

    var body: some View {
        TabView(selection: $selectedTab) {
            ChatView()
                .tabItem { Label("Messages", systemImage: "message.fill") }
                .tag(0)
            PlanningView()
                .tabItem { Label("Planification", systemImage: "calendar") }
                .tag(1)
            VaultView()
                .tabItem { Label("Vault", systemImage: "lock.fill") }
                .tag(2)
        }
        .tint(Color.orbText)
    }
}
