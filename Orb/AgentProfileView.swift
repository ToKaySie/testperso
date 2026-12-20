import SwiftUI

struct AgentProfileView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("agentName") private var agentName = "Orb"
    @AppStorage("agentStatus") private var agentStatus = "en ligne"
    @AppStorage("agentDescription") private var agentDescription = "Agent personnel de Nathan"
    @AppStorage("agentSymbol") private var agentSymbol = "sparkles"

    private let symbols: [(id: String, label: String)] = [
        ("sparkles", "Étincelles"),
        ("star.fill", "Étoile"),
        ("moon.stars.fill", "Lune"),
        ("brain.head.profile", "Esprit"),
        ("cpu.fill", "Puce"),
        ("wand.and.stars", "Baguette")
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    preview
                    customizationCard
                    note
                }
                .padding(18)
                .padding(.bottom, 24)
            }
            .background(Color.orbBackground.ignoresSafeArea())
            .navigationTitle("Profil de l'agent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") { dismiss() }
                        .font(.body.weight(.semibold))
                }
            }
        }
    }

    private var preview: some View {
        VStack(spacing: 10) {
            OrbAvatar(symbol: agentSymbol, size: 84)
            Text(agentName.isEmpty ? "Orb" : agentName)
                .font(.title3.weight(.bold))
            HStack(spacing: 5) {
                Circle().fill(Color.green).frame(width: 6, height: 6)
                Text(agentStatus.isEmpty ? "en ligne" : agentStatus)
                    .font(.subheadline)
                    .foregroundStyle(Color.orbSecondaryText)
            }
            if !agentDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(agentDescription)
                    .font(.footnote)
                    .foregroundStyle(Color.orbSecondaryText)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
    }

    private var customizationCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Personnaliser")
                .font(.headline)

            field(label: "Nom de l'agent") {
                TextField("Orb", text: $agentName)
                    .textFieldStyle(.plain)
            }

            field(label: "Sous-titre") {
                TextField("en ligne", text: $agentStatus)
                    .textFieldStyle(.plain)
            }

            field(label: "Description") {
                TextField("Agent personnel…", text: $agentDescription, axis: .vertical)
                    .lineLimit(2...4)
                    .textFieldStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Icône de l'agent")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.orbSecondaryText)
                    .textCase(.uppercase)
                Picker("Icône de l'agent", selection: $agentSymbol) {
                    ForEach(symbols, id: \.id) { symbol in
                        Label(symbol.label, systemImage: symbol.id).tag(symbol.id)
                    }
                }
                .pickerStyle(.menu)
            }
        }
        .padding(16)
        .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.orbSeparator, lineWidth: 0.5)
        )
    }

    private func field<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.orbSecondaryText)
                .textCase(.uppercase)
            content()
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(Color.orbSurfaceElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var note: some View {
        Text("Ces modifications sont enregistrées sur cet appareil. La connexion à ton agent réel (backend VPS / Telegram) arrivera dans une prochaine version.")
            .font(.footnote)
            .foregroundStyle(Color.orbSecondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
