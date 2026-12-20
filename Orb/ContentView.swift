import SwiftUI

struct ContentView: View {
    @AppStorage("orbTheme") private var orbTheme: String = LaunchOptions.themeInitial

    @State private var selectedTab = LaunchOptions.initialTab
    @State private var events: [PlanEvent] = PlanEvent.samples
    @State private var scheduleBlocks: [ScheduleBlock] = ScheduleBlock.samples

    var body: some View {
        TabView(selection: $selectedTab) {
            ChatView()
                .tabItem { Label("Messages", systemImage: "message.fill") }
                .tag(0)
            TasksView(events: events, scheduleBlocks: scheduleBlocks)
                .tabItem { Label("Tâches", systemImage: "list.bullet.clipboard.fill") }
                .tag(1)
            PlanningView(events: $events, scheduleBlocks: $scheduleBlocks)
                .tabItem { Label("Planification", systemImage: "calendar") }
                .tag(2)
            VaultView()
                .tabItem { Label("Vault", systemImage: "lock.fill") }
                .tag(3)
        }
        .tint(Color.orbText)
        .preferredColorScheme(orbTheme == "sombre" ? .dark : .light)
        .onAppear {
            if let forcedTheme = LaunchOptions.forcedTheme {
                orbTheme = forcedTheme
            }
        }
    }
}
