import Foundation
import Combine

// MARK: - Chat persistence

enum ChatStore {
    private static let key = "orbChatMessagesData"

    static func load() -> [ChatMessage] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([ChatMessage].self, from: data) else {
            return ChatMessage.samples
        }
        return decoded
    }

    static func save(_ messages: [ChatMessage]) {
        if let data = try? JSONEncoder().encode(messages) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func clear() {
        save([])
    }
}

// MARK: - Planning + sync

@MainActor
final class OrbPlanningStore: ObservableObject {
    @Published var events: [PlanEvent] = []
    @Published var scheduleBlocks: [ScheduleBlock] = []
    @Published var tasks: [HomeworkItem] = []
    @Published var revision: Int = 0
    @Published var syncStatus: String?
    @Published var isSyncing = false

    private var isDirty = false
    private var cacheKey = "orbPlanningCache"
    private var syncTask: Task<Void, Never>?

    init() {
        loadCache()
    }

    private func loadCache() {
        if let data = UserDefaults.standard.data(forKey: cacheKey),
           let snapshot = try? JSONDecoder().decode(PlanningSnapshot.self, from: data) {
            apply(snapshot)
        } else {
            events = PlanEvent.samples
            scheduleBlocks = ScheduleBlock.samples
            tasks = HomeworkItem.samples
            revision = 0
            saveCache()
        }
    }

    private func saveCache() {
        let snapshot = snapshot()
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: cacheKey)
        }
    }

    func snapshot() -> PlanningSnapshot {
        PlanningSnapshot(revision: revision, events: events, scheduleBlocks: scheduleBlocks, tasks: tasks)
    }

    private func apply(_ snapshot: PlanningSnapshot) {
        events = snapshot.events
        scheduleBlocks = snapshot.scheduleBlocks
        tasks = snapshot.tasks
        revision = snapshot.revision
        saveCache()
    }

    /// Mutation locale + sauvegarde cache + push serveur.
    func mutate(_ change: (inout PlanningSnapshot) -> Void) {
        var snap = snapshot()
        change(&snap)
        events = snap.events
        scheduleBlocks = snap.scheduleBlocks
        tasks = snap.tasks
        isDirty = true
        saveCache()
        Task { await push() }
    }

    func deleteEvent(_ event: PlanEvent) {
        mutate { $0.events.removeAll { $0.id == event.id } }
    }

    func deleteScheduleBlock(_ block: ScheduleBlock) {
        mutate { $0.scheduleBlocks.removeAll { $0.id == block.id } }
    }

    func deleteTask(_ task: HomeworkItem) {
        mutate { $0.tasks.removeAll { $0.id == task.id } }
    }

    private func refreshOnce() async throws {
        guard let client = OrbPlatformClient.configured() else { return }
        let remote = try await client.getPlanning()
        if remote.revision >= revision && !isDirty {
            apply(remote)
            syncStatus = nil
        }
    }

    func push() async {
        guard let client = OrbPlatformClient.configured(), isDirty else { return }
        isSyncing = true
        let sent = snapshot()
        isDirty = false
        do {
            let saved = try await client.putPlanning(sent)
            // Si aucune nouvelle modif n'est arrivée pendant l'envoi, on applique la version serveur.
            if !isDirty {
                apply(saved)
                syncStatus = nil
            }
        } catch {
            isDirty = true
            syncStatus = "Planning non synchronisé : \(error.localizedDescription)"
        }
        isSyncing = false
    }

    func startSyncLoop() async {
        guard syncTask == nil else { return }
        if OrbPlatformClient.configured() == nil {
            return
        }
        while !Task.isCancelled {
            do {
                if !isDirty {
                    try await refreshOnce()
                } else {
                    await push()
                }
            } catch {
                syncStatus = "Planning non synchronisé : \(error.localizedDescription)"
            }
            try? await Task.sleep(nanoseconds: 15_000_000_000)
        }
    }
}

// MARK: - Vault + sync Hermes vault

@MainActor
final class OrbVaultStore: ObservableObject {
    @Published var entries: [VaultEntry] = []
    @Published var syncStatus: String?

    private let keychainAccount = "vault"
    private var hasLocalCache = false

    init() {
        if let raw = KeychainStore.read(account: keychainAccount),
           let data = raw.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([VaultEntry].self, from: data) {
            entries = decoded
            hasLocalCache = true
        } else {
            entries = VaultEntry.samples
        }
    }

    private func saveLocal() {
        if let data = try? JSONEncoder().encode(entries),
           let raw = String(data: data, encoding: .utf8) {
            KeychainStore.save(raw, account: keychainAccount)
            hasLocalCache = true
        }
    }

    func add(_ entry: VaultEntry) {
        entries.append(entry)
        saveLocal()
        Task { await push() }
    }

    func update(_ entry: VaultEntry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index] = entry
        saveLocal()
        Task { await push() }
    }

    func delete(_ entry: VaultEntry) {
        entries.removeAll { $0.id == entry.id }
        saveLocal()
        Task { await push() }
    }

    func startSyncLoop() async {
        guard let client = OrbPlatformClient.configured() else { return }
        if !hasLocalCache {
            do {
                let remote = try await client.getVault()
                if !remote.isEmpty {
                    entries = remote
                    saveLocal()
                }
            } catch {
                // silencieux : on garde les exemples locaux
            }
        }
    }

    func push() async {
        guard let client = OrbPlatformClient.configured() else { return }
        do {
            try await client.putVault(entries)
            syncStatus = "Vault synchronisé avec Hermes"
        } catch {
            syncStatus = "Vault non synchronisé : \(error.localizedDescription)"
        }
    }
}
