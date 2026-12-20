import Foundation

struct MailboxMessage: Decodable, Identifiable, Sendable {
    let seq: Int
    let text: String
    let kind: String?

    var id: Int { seq }
}

private struct PollResult: Decodable {
    let messages: [MailboxMessage]
    let cursor: Int
}

/// Client de l'adaptateur de plateforme Hermes « orb » (plugin sur le VPS).
/// Envoi des messages + long-poll de la mailbox (réponses agent + résultats de cron).
struct OrbPlatformClient: Sendable {
    let baseURL: URL
    let token: String

    static func configured() -> OrbPlatformClient? {
        let transport = UserDefaults.standard.string(forKey: "orbTransport") ?? "adapter"
        guard transport == "adapter" else { return nil }
        let rawBase = UserDefaults.standard.string(forKey: "hermesBaseURL") ?? ""
        guard let baseURL = HermesClient.normalizedBaseURL(rawBase),
              let token = KeychainStore.read(),
              !token.isEmpty else {
            return nil
        }
        return OrbPlatformClient(baseURL: baseURL, token: token)
    }

    func checkConnection() async throws {
        var request = URLRequest(url: baseURL.appendingPathComponent("orb/health"))
        request.timeoutInterval = 10
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw HermesError.unauthorized
        }
        guard http.statusCode == 200 else { throw HermesError.badStatus(http.statusCode) }
    }

    func sendMessage(text: String) async throws {
        var request = URLRequest(url: baseURL.appendingPathComponent("orb/messages"))
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let body: [String: String] = [
            "chat_id": "nathan",
            "user_id": "nathan",
            "text": text,
            "message_id": UUID().uuidString
        ]
        request.httpBody = try JSONEncoder().encode(body)
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw HermesError.unauthorized
        }
        guard http.statusCode == 200 || http.statusCode == 202 else {
            throw HermesError.badStatus(http.statusCode)
        }
    }

    func pollMessages(after: Int, waitSeconds: Int = 20) async throws -> (messages: [MailboxMessage], cursor: Int) {
        var components = URLComponents(url: baseURL.appendingPathComponent("orb/messages"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "chat_id", value: "nathan"),
            URLQueryItem(name: "after", value: String(after)),
            URLQueryItem(name: "wait", value: String(waitSeconds))
        ]
        guard let url = components?.url else { throw HermesError.invalidBaseURL }
        var request = URLRequest(url: url)
        request.timeoutInterval = TimeInterval(waitSeconds + 15)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw HermesError.unauthorized
        }
        guard http.statusCode == 200 else { throw HermesError.badStatus(http.statusCode) }
        let result = try JSONDecoder().decode(PollResult.self, from: data)
        return (result.messages, result.cursor)
    }

    func ack(after: Int) async {
        var request = URLRequest(url: baseURL.appendingPathComponent("orb/ack"))
        request.httpMethod = "POST"
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = try? JSONEncoder().encode(["after": after])
        _ = try? await URLSession.shared.data(for: request)
    }
}
