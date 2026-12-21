import Foundation
import Combine

// MARK: - Chat persistence

enum ChatStore {
    private static let key = "orbChatMessagesData"

    /// Charge la conversation persistée. Une conversation vide sauvegardée (après
    /// « Vider la conversation ») reste vide ; sans sauvegarde, l'app réelle démarre
    /// vierge et seul le mode démo CI (`-demo 1`) charge les exemples.
    static func load() -> [ChatMessage] {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([ChatMessage].self, from: data) {
            return decoded
        }
        return LaunchOptions.demoMode ? ChatMessage.samples : []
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
    @Published var lastSyncedAt: Date?

    private let cacheKey = "orbPlanningCacheV2"
    private var isDirty = false
    private var isPushing = false

    init() {
        loadCache()
    }

    private func loadCache() {
        if let data = UserDefaults.standard.data(forKey: cacheKey),
           let snapshot = try? JSONDecoder().decode(PlanningSnapshot.self, from: data) {
            apply(snapshot)
            return
        }
        if LaunchOptions.demoMode {
            events = PlanEvent.samples
            scheduleBlocks = ScheduleBlock.samples
            tasks = HomeworkItem.samples
            revision = 0
            saveCache()
        }
    }

    private func saveCache() {
        if let data = try? JSONEncoder().encode(snapshot()) {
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

    /// Mutation locale + sauvegarde du cache + push serveur.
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

    // MARK: Événements

    func addEvent(_ event: PlanEvent) {
        mutate { $0.events.append(event) }
    }

    func updateEvent(_ event: PlanEvent) {
        mutate { snap in
            guard let index = snap.events.firstIndex(where: { $0.id == event.id }) else { return }
            snap.events[index] = event
        }
    }

    func deleteEvent(_ event: PlanEvent) {
        mutate { $0.events.removeAll { $0.id == event.id } }
    }

    // MARK: Emploi du temps

    func addScheduleBlock(_ block: ScheduleBlock) {
        mutate { $0.scheduleBlocks.append(block) }
    }

    func updateScheduleBlock(_ block: ScheduleBlock) {
        mutate { snap in
            guard let index = snap.scheduleBlocks.firstIndex(where: { $0.id == block.id }) else { return }
            snap.scheduleBlocks[index] = block
        }
    }

    func deleteScheduleBlock(_ block: ScheduleBlock) {
        mutate { $0.scheduleBlocks.removeAll { $0.id == block.id } }
    }

    // MARK: Devoirs / tâches

    func addTask(_ task: HomeworkItem) {
        mutate { $0.tasks.append(task) }
    }

    func updateTask(_ task: HomeworkItem) {
        mutate { snap in
            guard let index = snap.tasks.firstIndex(where: { $0.id == task.id }) else { return }
            snap.tasks[index] = task
        }
    }

    func deleteTask(_ task: HomeworkItem) {
        mutate { $0.tasks.removeAll { $0.id == task.id } }
    }

    /// Vide entièrement le planning (événements, emploi du temps, tâches) et pousse l'état vide au VPS.
    func clearAll() {
        mutate { snap in
            snap.events = []
            snap.scheduleBlocks = []
            snap.tasks = []
        }
    }

    // MARK: Synchronisation

    private func refreshOnce() async throws {
        guard let client = OrbPlatformClient.configured() else { return }
        let remote = try await client.getPlanning()
        if !isDirty {
            if remote != snapshot() {
                apply(remote)
            }
            syncStatus = nil
            lastSyncedAt = Date()
        }
    }

    func push() async {
        guard !isPushing else { return }
        guard OrbPlatformClient.configured() != nil else { return }
        isPushing = true
        isSyncing = true
        defer {
            isPushing = false
            isSyncing = false
        }

        while isDirty {
            guard let client = OrbPlatformClient.configured() else {
                isDirty = true
                break
            }
            let sent = snapshot()
            isDirty = false
            do {
                let saved = try await client.putPlanning(sent)
                if isDirty {
                    // Nouvelles modifs locales pendant l'envoi : on les garde et on
                    // adopte la révision serveur comme nouvelle base pour le prochain PUT.
                    revision = saved.revision
                    saveCache()
                } else {
                    apply(saved)
                }
                syncStatus = nil
                lastSyncedAt = Date()
            } catch OrbPlanningSyncError.conflict(let server) {
                // Conflit de révision : l'agent Hermes a modifié le planning entre-temps,
                // sa version fait foi et sera renvoyée à l'app.
                isDirty = false
                apply(server)
                syncStatus = "Planning actualisé depuis Hermes (modification concurrente)."
                lastSyncedAt = Date()
                break
            } catch {
                isDirty = true
                syncStatus = "Planning non synchronisé : \(error.localizedDescription)"
                break
            }
        }
    }

    func syncNow() async {
        guard OrbPlatformClient.configured() != nil else { return }
        if isDirty {
            await push()
            return
        }
        do {
            try await refreshOnce()
        } catch {
            syncStatus = "Planning non synchronisé : \(error.localizedDescription)"
        }
    }

    func startSyncLoop() async {
        guard OrbPlatformClient.configured() != nil else { return }
        await syncNow()
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            if Task.isCancelled { break }
            await syncNow()
        }
    }
}

// MARK: - Vault + sync Hermes vault

@MainActor
final class OrbVaultStore: ObservableObject {
    @Published var entries: [VaultEntry] = []
    @Published var syncStatus: String?
    @Published var isSyncing = false

    private let keychainAccount = "vault"
    private var hasLocalCache = false
    private var needsPush = false
    private var isPushing = false

    init() {
        if let raw = KeychainStore.read(account: keychainAccount),
           let data = raw.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([VaultEntry].self, from: data) {
            entries = decoded
            hasLocalCache = true
        } else if LaunchOptions.demoMode {
            entries = VaultEntry.samples
            hasLocalCache = true
        } else {
            entries = []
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
        schedulePush()
    }

    func update(_ entry: VaultEntry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index] = entry
        saveLocal()
        schedulePush()
    }

    func delete(_ entry: VaultEntry) {
        entries.removeAll { $0.id == entry.id }
        saveLocal()
        schedulePush()
    }

    private func schedulePush() {
        needsPush = true
        Task { await push() }
    }

    func push() async {
        guard !isPushing else { return }
        guard let client = OrbPlatformClient.configured() else {
            syncStatus = "Vault non synchronisé : connexion Hermes non configurée."
            return
        }
        isPushing = true
        isSyncing = true
        defer {
            isPushing = false
            isSyncing = false
        }
        while needsPush {
            needsPush = false
            let snapshot = entries
            do {
                try await client.putVault(snapshot)
                syncStatus = "Vault synchronisé avec Hermes"
            } catch {
                needsPush = true
                syncStatus = "Vault non synchronisé : \(error.localizedDescription)"
                break
            }
        }
    }

    func syncNow() async {
        guard let client = OrbPlatformClient.configured() else { return }
        if needsPush {
            await push()
            return
        }
        // Aucun push local en attente : le serveur fait foi. Cela récupère
        // aussi les entrées Hermes adoptées côté VPS (mapping créé sur le
        // serveur), qui apparaissent alors dans l'app sans rien saisir.
        do {
            let remote = try await client.getVault()
            if remote != entries {
                entries = remote
                saveLocal()
            }
            if !remote.isEmpty {
                syncStatus = "Vault synchronisé avec Hermes"
            }
        } catch {
            syncStatus = "Vault non synchronisé : \(error.localizedDescription)"
        }
    }

    func startSyncLoop() async {
        guard OrbPlatformClient.configured() != nil else { return }
        while !Task.isCancelled {
            await syncNow()
            try? await Task.sleep(nanoseconds: 20_000_000_000)
        }
    }
}
