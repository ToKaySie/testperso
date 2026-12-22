import Foundation

/// Pièce jointe envoyée au plugin Orb (base64) : l'agent la reçoit sur le VPS.
struct OrbAttachmentPayload: Codable, Sendable {
    let filename: String
    let mimeType: String
    let dataBase64: String

    enum CodingKeys: String, CodingKey {
        case filename
        case mimeType = "mime_type"
        case dataBase64 = "data_base64"
    }
}

private struct SendMessageBody: Encodable {
    let chatID: String
    let userID: String
    let text: String
    let messageID: String
    let attachments: [OrbAttachmentPayload]?

    enum CodingKeys: String, CodingKey {
        case chatID = "chat_id"
        case userID = "user_id"
        case text
        case messageID = "message_id"
        case attachments
    }
}

struct MailboxMessage: Decodable, Identifiable, Sendable {
    let seq: Int
    let text: String
    let kind: String?
    let attachments: [MailboxAttachment]?

    var id: Int { seq }
}

/// Fichier joint envoyé par l'agent (base64), à afficher dans la conversation.
struct MailboxAttachment: Decodable, Sendable {
    let filename: String
    let mimeType: String?
    let dataBase64: String?

    enum CodingKeys: String, CodingKey {
        case filename
        case mimeType = "mime_type"
        case dataBase64 = "data_base64"
    }
}

struct OrbCurrentModel: Decodable {
    let provider: String?
    let model: String?
}

struct OrbProvider: Decodable, Identifiable {
    let id: String
    let label: String
    let models: [String]
    let current: Bool
}

struct OrbModelsResponse: Decodable {
    let current: OrbCurrentModel?
    let providers: [OrbProvider]
}

struct OrbModelResult: Decodable {
    let ok: Bool
    let provider: String?
    let model: String?
    let requiresRestart: Bool?
    let note: String?
}

enum OrbPlanningSyncError: LocalizedError {
    case conflict(PlanningSnapshot)

    var errorDescription: String? {
        switch self {
        case .conflict:
            return "Le planning a été modifié ailleurs (agent Hermes)."
        }
    }
}

struct PlanningSnapshot: Codable, Equatable {
    var revision: Int
    var events: [PlanEvent]
    var scheduleBlocks: [ScheduleBlock]
    var tasks: [HomeworkItem]

    init(revision: Int = 0, events: [PlanEvent], scheduleBlocks: [ScheduleBlock], tasks: [HomeworkItem]) {
        self.revision = revision
        self.events = events
        self.scheduleBlocks = scheduleBlocks
        self.tasks = tasks
    }
}

private struct VaultPayload: Codable {
    let entries: [VaultEntry]
}

private struct PlanningPushBody: Codable {
    let baseRevision: Int
    let events: [PlanEvent]
    let scheduleBlocks: [ScheduleBlock]
    let tasks: [HomeworkItem]
}

extension OrbPlatformClient {
    private func authorizedRequest(_ path: String, method: String = "GET") -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = method
        request.timeoutInterval = 20
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }

    func getPlanning() async throws -> PlanningSnapshot {
        let request = authorizedRequest("orb/planning")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        if http.statusCode == 401 || http.statusCode == 403 { throw HermesError.unauthorized }
        guard http.statusCode == 200 else { throw HermesError.badStatus(http.statusCode) }
        return try JSONDecoder().decode(PlanningSnapshot.self, from: data)
    }

    func putPlanning(_ snapshot: PlanningSnapshot) async throws -> PlanningSnapshot {
        var request = authorizedRequest("orb/planning", method: "PUT")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body = PlanningPushBody(
            baseRevision: snapshot.revision,
            events: snapshot.events,
            scheduleBlocks: snapshot.scheduleBlocks,
            tasks: snapshot.tasks
        )
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        if http.statusCode == 401 || http.statusCode == 403 { throw HermesError.unauthorized }
        if http.statusCode == 409 {
            if let server = try? JSONDecoder().decode(PlanningSnapshot.self, from: data) {
                throw OrbPlanningSyncError.conflict(server)
            }
        }
        guard http.statusCode == 200 else { throw HermesError.badStatus(http.statusCode) }
        return try JSONDecoder().decode(PlanningSnapshot.self, from: data)
    }

    func getModels() async throws -> OrbModelsResponse {
        let request = authorizedRequest("orb/models")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        if http.statusCode == 401 || http.statusCode == 403 { throw HermesError.unauthorized }
        guard http.statusCode == 200 else { throw HermesError.badStatus(http.statusCode) }
        return try JSONDecoder().decode(OrbModelsResponse.self, from: data)
    }

    func putModel(provider: String, model: String) async throws -> OrbModelResult {
        var request = authorizedRequest("orb/model", method: "PUT")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        struct Body: Encodable {
            let provider: String
            let model: String
        }
        request.httpBody = try JSONEncoder().encode(Body(provider: provider, model: model))
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        if http.statusCode == 401 || http.statusCode == 403 { throw HermesError.unauthorized }
        guard http.statusCode == 200 else { throw HermesError.badStatus(http.statusCode) }
        return try JSONDecoder().decode(OrbModelResult.self, from: data)
    }

    func getVault() async throws -> [VaultEntry] {
        let request = authorizedRequest("orb/vault")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        if http.statusCode == 401 || http.statusCode == 403 { throw HermesError.unauthorized }
        guard http.statusCode == 200 else { throw HermesError.badStatus(http.statusCode) }
        return try JSONDecoder().decode(VaultPayload.self, from: data).entries
    }

    func putVault(_ entries: [VaultEntry]) async throws {
        var request = authorizedRequest("orb/vault", method: "PUT")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(VaultPayload(entries: entries))
        let (data, response) = try await URLSession.shared.data(for: request)
        _ = data
        guard let http = response as? HTTPURLResponse else { throw HermesError.invalidBaseURL }
        if http.statusCode == 401 || http.statusCode == 403 { throw HermesError.unauthorized }
        guard http.statusCode == 200 else { throw HermesError.badStatus(http.statusCode) }
    }
}

private struct PollResult: Decodable {
    let messages: [MailboxMessage]
    let cursor: Int
    let typing: Bool?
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

    func sendMessage(text: String, attachments: [OrbAttachmentPayload] = []) async throws {
        var request = URLRequest(url: baseURL.appendingPathComponent("orb/messages"))
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let body = SendMessageBody(
            chatID: "nathan",
            userID: "nathan",
            text: text,
            messageID: UUID().uuidString,
            attachments: attachments.isEmpty ? nil : attachments
        )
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

    func pollMessages(after: Int, waitSeconds: Int = 20, typing: Bool? = nil) async throws -> (messages: [MailboxMessage], cursor: Int, typing: Bool?) {
        var components = URLComponents(url: baseURL.appendingPathComponent("orb/messages"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "chat_id", value: "nathan"),
            URLQueryItem(name: "after", value: String(after)),
            URLQueryItem(name: "wait", value: String(waitSeconds))
        ]
        if let typing {
            components?.queryItems?.append(URLQueryItem(name: "typing", value: typing ? "1" : "0"))
        }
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
        return (result.messages, result.cursor, result.typing)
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
