import Foundation
import Security

struct HermesChatMessage: Codable, Sendable {
    let role: String
    let content: String
}

enum HermesError: LocalizedError {
    case invalidBaseURL
    case badStatus(Int)
    case unauthorized

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "URL du serveur Hermes invalide."
        case .badStatus(let code):
            return "Hermes a répondu avec le code \(code)."
        case .unauthorized:
            return "Clé API refusée par Hermes (401)."
        }
    }
}

/// Client du gateway Hermes (API server compatible OpenAI, streaming SSE).
struct HermesClient: Sendable {
    let baseURL: URL
    let apiKey: String

    static func normalizedBaseURL(_ raw: String) -> URL? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.hasSuffix("/") { text.removeLast() }
        guard !text.isEmpty else { return nil }
        if !text.contains("://") {
            text = "https://" + text
        }
        return URL(string: text)
    }

    static func configured() -> HermesClient? {
        let transport = UserDefaults.standard.string(forKey: "orbTransport") ?? "adapter"
        guard transport != "adapter" else { return nil }
        let rawBase = UserDefaults.standard.string(forKey: "hermesBaseURL") ?? ""
        guard let baseURL = normalizedBaseURL(rawBase),
              let apiKey = KeychainStore.read(),
              !apiKey.isEmpty else {
            return nil
        }
        return HermesClient(baseURL: baseURL, apiKey: apiKey)
    }

    private struct ChatRequest: Encodable, Sendable {
        let model: String
        let messages: [HermesChatMessage]
        let stream: Bool
    }

    private struct StreamChunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable {
                let content: String?
            }
            let delta: Delta?
        }
        let choices: [Choice]?
    }

    func checkConnection() async throws {
        try await performHealthCheck()
        try await performModelsCheck()
    }

    private func performHealthCheck() async throws {
        var request = URLRequest(url: baseURL.appendingPathComponent("health"))
        request.timeoutInterval = 10
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        guard http.statusCode == 200 else { throw HermesError.badStatus(http.statusCode) }
    }

    private func performModelsCheck() async throws {
        var request = URLRequest(url: baseURL.appendingPathComponent("v1/models"))
        request.timeoutInterval = 10
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw HermesError.unauthorized
        }
        guard http.statusCode == 200 else { throw HermesError.badStatus(http.statusCode) }
    }

    func streamChat(history: [HermesChatMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    var request = URLRequest(url: baseURL.appendingPathComponent("v1/chat/completions"))
                    request.httpMethod = "POST"
                    request.timeoutInterval = 300
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
                    request.setValue("orb-iphone-main", forHTTPHeaderField: "X-Hermes-Session-Id")
                    request.setValue("agent:main:orb:dm:nathan", forHTTPHeaderField: "X-Hermes-Session-Key")
                    request.setValue(UUID().uuidString, forHTTPHeaderField: "Idempotency-Key")

                    let systemPrompt = HermesChatMessage(
                        role: "system",
                        content: "Tu es Orb, l'agent personnel de Nathan, via son application iPhone. Réponds en français, de façon claire et concise, style messagerie."
                    )
                    let body = ChatRequest(model: "hermes-agent", messages: [systemPrompt] + history, stream: true)
                    request.httpBody = try JSONEncoder().encode(body)

                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    guard let http = response as? HTTPURLResponse else {
                        throw HermesError.invalidBaseURL
                    }
                    if http.statusCode == 401 || http.statusCode == 403 {
                        throw HermesError.unauthorized
                    }
                    guard http.statusCode == 200 else {
                        throw HermesError.badStatus(http.statusCode)
                    }

                    var currentEvent = ""
                    for try await line in bytes.lines {
                        if line.hasPrefix(":") {
                            continue // keepalive SSE
                        }
                        if line.hasPrefix("event:") {
                            currentEvent = line.dropFirst(6).trimmingCharacters(in: .whitespaces)
                            continue
                        }
                        guard line.hasPrefix("data:") else { continue }
                        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                        if payload == "[DONE]" { break }
                        if currentEvent == "hermes.tool.progress" {
                            currentEvent = ""
                            continue
                        }
                        currentEvent = ""
                        guard let data = payload.data(using: .utf8),
                              let chunk = try? JSONDecoder().decode(StreamChunk.self, from: data),
                              let content = chunk.choices?.first?.delta?.content,
                              !content.isEmpty else {
                            continue
                        }
                        continuation.yield(content)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }
}

enum KeychainStore {
    private static let service = "com.perso.orb.hermes"

    static func save(_ value: String, account: String = "apiKey") {
        guard let data = value.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(attributes as CFDictionary, nil)
    }

    /// La vérification en arrière-plan doit lire le jeton téléphone verrouillé.
    static func allowBackgroundRead() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        let update = [kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        SecItemUpdate(query as CFDictionary, update as CFDictionary)
    }

    static func read(account: String = "apiKey") -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
