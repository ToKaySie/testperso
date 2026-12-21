import SwiftUI

struct AgentProfileView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("agentName") private var agentName = "Orb"
    @AppStorage("agentDescription") private var agentDescription = "Agent personnel de Nathan"
    @AppStorage("agentSymbol") private var agentSymbol = "sparkles"
    @AppStorage("hermesBaseURL") private var hermesBaseURL = ""
    @AppStorage("orbTransport") private var orbTransport = "adapter"

    @State private var hermesAPIKey = ""
    @State private var connectionStatus: String?
    @State private var isTestingConnection = false
    @State private var orbProviders: [OrbProvider] = []
    @State private var currentProviderLabel: String?
    @State private var currentModelLabel: String?
    @State private var selectedProviderID: String = ""
    @State private var modelDraft: String = ""
    @State private var modelsStatus: String?
    @State private var isLoadingModels = false
    @State private var isApplyingModel = false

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
                    modelsCard
                    connectionCard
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
            .task {
                if hermesAPIKey.isEmpty {
                    hermesAPIKey = KeychainStore.read() ?? ""
                }
                await loadModels()
            }
        }
    }

    private var preview: some View {
        VStack(spacing: 10) {
            OrbAvatar(symbol: agentSymbol, size: 84)
            Text(agentName.isEmpty ? "Orb" : agentName)
                .font(.title3.weight(.bold))
            Text("en ligne")
                .font(.subheadline)
                .foregroundStyle(Color.orbSecondaryText)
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

    private var selectedProvider: OrbProvider? {
        orbProviders.first { $0.id == selectedProviderID }
    }

    private var modelsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "cpu.fill")
                    .font(.headline)
                Text("Modèles")
                    .font(.headline)
            }

            if let currentProviderLabel, let currentModelLabel {
                Text("Actuel : \(currentProviderLabel) · \(currentModelLabel)")
                    .font(.subheadline.weight(.semibold))
            }

            if orbProviders.isEmpty {
                Text(modelsStatus ?? "Aucun provider récupéré pour le moment.")
                    .font(.footnote)
                    .foregroundStyle(Color.orbSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Provider")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.orbSecondaryText)
                        .textCase(.uppercase)
                    Picker("Provider", selection: $selectedProviderID) {
                        ForEach(orbProviders) { provider in
                            Text(provider.current ? "\(provider.label) ✓" : provider.label)
                                .tag(provider.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: selectedProviderID) { _, _ in
                        if let provider = selectedProvider {
                            modelDraft = provider.models.first ?? modelDraft
                        }
                    }
                }

                if let provider = selectedProvider, !provider.models.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Modèle")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.orbSecondaryText)
                            .textCase(.uppercase)
                        Picker("Modèle", selection: $modelDraft) {
                            ForEach(pickerModels(for: provider), id: \.self) { model in
                                Text(model).tag(model)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }

                field(label: "Nom du modèle") {
                    TextField("Ex. claude-sonnet-4-5", text: $modelDraft)
                        .textFieldStyle(.plain)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }

            Button {
                Task { await applyModel() }
            } label: {
                HStack(spacing: 8) {
                    if isApplyingModel {
                        ProgressView()
                    } else {
                        Image(systemName: "bolt.horizontal.circle.fill")
                    }
                    Text(isApplyingModel ? "Application…" : "Appliquer le modèle")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
            }
            .buttonStyle(.glass)
            .disabled(isApplyingModel || selectedProviderID.isEmpty || modelDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            HStack(spacing: 8) {
                Button("Actualiser la liste") {
                    Task { await loadModels() }
                }
                .font(.caption.weight(.semibold))
                .disabled(isLoadingModels)
                if isLoadingModels {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            if let modelsStatus, !orbProviders.isEmpty {
                Text(modelsStatus)
                    .font(.footnote)
                    .foregroundStyle(Color.orbSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("Le modèle s'applique au gateway Hermes : après l'application, redémarre le gateway sur le VPS (ou attends son redémarrage) pour qu'il prenne effet partout.")
                .font(.caption)
                .foregroundStyle(Color.orbSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.orbSeparator, lineWidth: 0.5)
        )
    }

    private func pickerModels(for provider: OrbProvider) -> [String] {
        if provider.models.contains(modelDraft) || modelDraft.isEmpty {
            return provider.models
        }
        return provider.models + [modelDraft]
    }

    private func loadModels() async {
        guard let client = OrbPlatformClient.configured() else {
            modelsStatus = "Configure d'abord la connexion Hermes (transport Adaptateur Orb ci-dessous) pour lister les modèles."
            return
        }
        isLoadingModels = true
        defer { isLoadingModels = false }
        do {
            let response = try await client.getModels()
            orbProviders = response.providers
            currentProviderLabel = response.current?.provider
            currentModelLabel = response.current?.model
            if let current = response.current?.provider, response.providers.contains(where: { $0.id == current }) {
                selectedProviderID = current
            } else if selectedProviderID.isEmpty {
                selectedProviderID = response.providers.first?.id ?? ""
            }
            if let model = response.current?.model, !model.isEmpty {
                modelDraft = model
            } else if let provider = selectedProvider, let first = provider.models.first {
                modelDraft = first
            }
            modelsStatus = response.providers.isEmpty
                ? "Aucun provider détecté côté Hermes pour le moment."
                : nil
        } catch {
            if let hermesError = error as? HermesError, case .badStatus(404) = hermesError {
                modelsStatus = "Modèles indisponibles : mets à jour le plugin orb sur le VPS (v1.4.0), puis actualise."
            } else {
                modelsStatus = "Impossible de récupérer les modèles : \(error.localizedDescription)"
            }
        }
    }

    private func applyModel() async {
        guard let client = OrbPlatformClient.configured() else {
            modelsStatus = "Configure d'abord la connexion Hermes (transport Adaptateur Orb ci-dessous)."
            return
        }
        let provider = selectedProviderID.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = modelDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !provider.isEmpty, !model.isEmpty else {
            modelsStatus = "Choisis un provider et un nom de modèle."
            return
        }
        isApplyingModel = true
        defer { isApplyingModel = false }
        do {
            let result = try await client.putModel(provider: provider, model: model)
            await loadModels()
            modelsStatus = result.note ?? "Modèle appliqué : \(provider) · \(model)"
        } catch {
            modelsStatus = "Échec : \(error.localizedDescription)"
        }
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "network")
                    .font(.headline)
                Text("Connexion Hermes")
                    .font(.headline)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Transport")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.orbSecondaryText)
                    .textCase(.uppercase)
                Picker("Transport", selection: $orbTransport) {
                    Text("Adaptateur Orb").tag("adapter")
                    Text("API Hermes").tag("api")
                }
                .pickerStyle(.segmented)
            }

            field(label: "URL du serveur") {
                TextField("https://hermes.ton-domaine.fr", text: $hermesBaseURL)
                    .textFieldStyle(.plain)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            field(label: orbTransport == "adapter" ? "Jeton Orb (ORB_TOKEN)" : "Clé API (API_SERVER_KEY)") {
                SecureField("Coller la clé générée sur le VPS", text: $hermesAPIKey)
                    .textFieldStyle(.plain)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            Button {
                testConnection()
            } label: {
                HStack(spacing: 8) {
                    if isTestingConnection {
                        ProgressView()
                    } else {
                        Image(systemName: "bolt.horizontal.circle.fill")
                    }
                    Text(isTestingConnection ? "Connexion en cours…" : "Enregistrer et tester")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
            }
            .buttonStyle(.glass)
            .disabled(isTestingConnection)

            if let connectionStatus {
                Text(connectionStatus)
                    .font(.footnote)
                    .foregroundStyle(Color.orbSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(orbTransport == "adapter"
                ? "L'adaptateur Orb (plugin Hermes, port 8650) doit être installé sur ton VPS et accessible en HTTPS ou via ton VPN WireGuard. Les cron livrés en deliver=orb,telegram arrivent ici, même app fermée (mailbox relevée à l'ouverture). La clé reste dans le trousseau iOS."
                : "Hermes doit exposer son API server (port 8642) via HTTPS public ou ton VPN WireGuard. La clé reste dans le trousseau iOS, jamais dans le code.")
                .font(.caption)
                .foregroundStyle(Color.orbSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.orbSeparator, lineWidth: 0.5)
        )
    }

    private func testConnection() {
        guard let baseURL = HermesClient.normalizedBaseURL(hermesBaseURL) else {
            connectionStatus = "URL invalide. Exemple : https://hermes.ton-domaine.fr ou l'IP VPN de ton VPS."
            return
        }
        let key = hermesAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            connectionStatus = "Clé API manquante. Génère-la sur le VPS puis colle-la ici."
            return
        }
        KeychainStore.save(key)
        isTestingConnection = true
        connectionStatus = nil
        Task {
            do {
                if orbTransport == "adapter" {
                    try await OrbPlatformClient(baseURL: baseURL, token: key).checkConnection()
                } else {
                    try await HermesClient(baseURL: baseURL, apiKey: key).checkConnection()
                }
                connectionStatus = "Connexion OK ✅ Hermes répond sur \(baseURL.absoluteString). Tu peux discuter avec lui dans Messages."
            } catch {
                connectionStatus = "Échec : \(error.localizedDescription)"
            }
            isTestingConnection = false
        }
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
        Text("Le nom, la description et l'icône sont enregistrés sur cet appareil. Une fois la connexion au VPS testée ci-dessus, Messages discute en direct avec ton agent Hermes.")
            .font(.footnote)
            .foregroundStyle(Color.orbSecondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
