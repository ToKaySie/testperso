import SwiftUI

struct ContentView: View {
    @State private var selectedTab: Int = {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-tab"), index + 1 < args.count, let value = Int(args[index + 1]) {
            return value
        }
        return 0
    }()

    var body: some View {
        TabView(selection: $selectedTab) {
            AccueilView()
                .tabItem { Label("Accueil", systemImage: "house.fill") }
                .tag(0)
            NotesView()
                .tabItem { Label("Notes", systemImage: "note.text") }
                .tag(1)
            ReglagesView()
                .tabItem { Label("Réglages", systemImage: "gearshape.fill") }
                .tag(2)
        }
        .tint(.indigo)
    }
}

struct AccueilView: View {
    @State private var isActive = true
    @State private var refreshCount = 3
    @State private var lastRefresh = "Aujourd'hui, 09:41"

    private let apps: [(name: String, subtitle: String, days: Int, color: Color, symbol: String)] = [
        ("DemoPerso", "Cette application de démo", 7, .indigo, "sparkles"),
        ("Notes", "Bloc-notes local", 7, .blue, "note.text"),
        ("Calculatrice", "Calculs du quotidien", 7, .orange, "plus.forwardslash.minus")
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                background
                ScrollView {
                    VStack(spacing: 18) {
                        header
                        statusCard
                        actions
                        stats
                        appsSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Accueil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        refreshCount += 1
                        lastRefresh = "À l'instant"
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Rafraîchir")
                }
            }
        }
    }

    private var background: some View {
        LinearGradient(
            colors: [Color.indigo.opacity(0.28), Color.cyan.opacity(0.16), Color.clear],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .background(Color(.systemGroupedBackground))
        .ignoresSafeArea()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("DemoPerso")
                .font(.system(size: 38, weight: .bold, design: .rounded))
            Text("SwiftUI · iOS 26 · Liquid Glass")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private var statusCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(.white.opacity(0.22))
                    .frame(width: 74, height: 74)
                Image(systemName: isActive ? "checkmark" : "power")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.white)
            }
            Text(isActive ? "ACTIVÉ" : "EN VEILLE")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text(isActive ? "Tout est à jour · \(refreshCount) rafraîchissements" : "Appuie pour activer")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.92))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .background(
            LinearGradient(
                colors: isActive ? [Color.green, Color.teal] : [Color.gray, Color.secondary],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 30, style: .continuous)
        )
        .shadow(color: (isActive ? Color.green : Color.gray).opacity(0.35), radius: 18, y: 8)
        .onTapGesture {
            withAnimation(.snappy) {
                isActive.toggle()
                if isActive { refreshCount += 1 }
            }
        }
    }

    private var actions: some View {
        GlassEffectContainer(spacing: 14) {
            HStack(spacing: 14) {
                Button {
                    refreshCount += 1
                    lastRefresh = "À l'instant"
                } label: {
                    Label("Rafraîchir", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .tint(.indigo)

                Button {
                    withAnimation(.snappy) { isActive.toggle() }
                } label: {
                    Label(isActive ? "Pause" : "Activer", systemImage: isActive ? "pause.fill" : "play.fill")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glass)
            }
        }
    }

    private var stats: some View {
        HStack(spacing: 12) {
            statCard(title: "Dernier refresh", value: lastRefresh, symbol: "clock.fill", tint: .indigo)
            statCard(title: "Apps suivies", value: "\(apps.count)", symbol: "square.stack.3d.up.fill", tint: .cyan)
        }
    }

    private func statCard(title: String, value: String, symbol: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(tint)
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }

    private var appsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Mes apps")
                .font(.title3.bold())
                .padding(.leading, 4)
            VStack(spacing: 10) {
                ForEach(apps, id: \.name) { app in
                    HStack(spacing: 14) {
                        Image(systemName: app.symbol)
                            .font(.title3)
                            .foregroundStyle(.white)
                            .frame(width: 46, height: 46)
                            .background(app.color.gradient, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(app.name)
                                .font(.headline)
                            Text(app.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(app.days) j")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.green)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(.green.opacity(0.14), in: Capsule())
                    }
                    .padding(14)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
                }
            }
        }
    }
}

struct NotesView: View {
    @State private var notes: [String] = [
        "Bienvenue dans DemoPerso 👋",
        "App construite avec SwiftUI pour iOS 26",
        "Le verre liquide s'adapte au fond coloré"
    ]
    @State private var draft = ""

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color.purple.opacity(0.22), Color.blue.opacity(0.14), Color.clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .background(Color(.systemGroupedBackground))
                .ignoresSafeArea()

                VStack(spacing: 14) {
                    GlassEffectContainer(spacing: 12) {
                        HStack(spacing: 10) {
                            TextField("Nouvelle note…", text: $draft)
                                .textFieldStyle(.plain)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)
                            Button {
                                let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !trimmed.isEmpty else { return }
                                withAnimation(.snappy) { notes.insert(trimmed, at: 0) }
                                draft = ""
                            } label: {
                                Image(systemName: "plus")
                                    .font(.headline)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(.purple)
                        }
                        .padding(10)
                        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 26))
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)

                    List {
                        ForEach(notes, id: \.self) { note in
                            HStack(spacing: 12) {
                                Image(systemName: "note.text")
                                    .foregroundStyle(.purple)
                                Text(note)
                            }
                            .padding(.vertical, 4)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .swipeActions {
                                Button(role: .destructive) {
                                    withAnimation { notes.removeAll { $0 == note } }
                                } label: {
                                    Label("Supprimer", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Notes")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}

struct ReglagesView: View {
    @AppStorage("autoRefresh") private var autoRefresh = true
    @AppStorage("localVPN") private var localVPN = true
    @AppStorage("notifications") private var notifications = false

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color.teal.opacity(0.22), Color.indigo.opacity(0.14), Color.clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .background(Color(.systemGroupedBackground))
                .ignoresSafeArea()

                List {
                    Section {
                        HStack(spacing: 14) {
                            Image(systemName: "sparkles")
                                .font(.title2)
                                .foregroundStyle(.white)
                                .frame(width: 48, height: 48)
                                .background(Color.indigo.gradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("DemoPerso")
                                    .font(.headline)
                                Text("Version 1.0 · iOS 26+")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 6)
                    }

                    Section("Rafraîchissement") {
                        Toggle("Rafraîchissement automatique", isOn: $autoRefresh)
                        Toggle("VPN local en veille", isOn: $localVPN)
                        Toggle("Notifications", isOn: $notifications)
                        LabeledContent("Dernier contrôle", value: "09:41")
                    }

                    Section("À propos") {
                        LabeledContent("Interface", value: "Liquid Glass")
                        LabeledContent("Framework", value: "SwiftUI")
                        LabeledContent("Appareil", value: "Simulateur iOS 26")
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}

#Preview {
    ContentView()
}
