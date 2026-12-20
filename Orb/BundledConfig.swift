import Foundation

/// Applique la configuration embarquée dans l'IPA au lancement de l'app.
/// Le fichier `orb-config.json` est injecté localement, au moment de
/// l'installation, depuis le `.env` du PC (`scripts/install-orb.ps1`).
/// Il n'existe jamais dans l'IPA public de GitHub : aucun secret n'y transite.
/// La config embarquée ne s'applique que si sa version est plus récente que
/// celle déjà appliquée : les réglages faits dans l'app sont conservés ensuite.
enum BundledConfigLoader {
    private struct Config: Decodable {
        let version: Int?
        let baseURL: String?
        let token: String?
        let transport: String?
        let theme: String?
        let agentName: String?
        let agentDescription: String?
        let agentSymbol: String?
    }

    private static let appliedVersionKey = "orbBundledConfigVersion"

    static func applyIfNewer() {
        guard let url = Bundle.main.url(forResource: "orb-config", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let config = try? JSONDecoder().decode(Config.self, from: data),
              let version = config.version, version > 0 else {
            return
        }

        let defaults = UserDefaults.standard
        guard version > defaults.integer(forKey: appliedVersionKey) else { return }

        if let value = config.baseURL, !value.isEmpty {
            defaults.set(value, forKey: "hermesBaseURL")
        }
        if let value = config.transport, !value.isEmpty {
            defaults.set(value, forKey: "orbTransport")
        }
        if let value = config.theme, !value.isEmpty {
            defaults.set(value, forKey: "orbTheme")
        }
        if let value = config.agentName, !value.isEmpty {
            defaults.set(value, forKey: "agentName")
        }
        if let value = config.agentDescription, !value.isEmpty {
            defaults.set(value, forKey: "agentDescription")
        }
        if let value = config.agentSymbol, !value.isEmpty {
            defaults.set(value, forKey: "agentSymbol")
        }
        if let token = config.token, !token.isEmpty {
            KeychainStore.save(token)
        }

        defaults.set(version, forKey: appliedVersionKey)
    }
}
