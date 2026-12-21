import SwiftUI
import UIKit

struct VaultView: View {
    @ObservedObject var store: OrbVaultStore

    @State private var query = ""
    @State private var revealed: Set<UUID> = []
    @State private var copiedID: UUID?
    @State private var editingEntry: VaultEntry?
    @State private var showAddSheet = false

    private var entries: [VaultEntry] { store.entries }

    private var headerSubtitle: String {
        if entries.isEmpty { return "Aucun accès" }
        if let status = store.syncStatus, status.contains("non synchronisé") {
            return "\(entries.count) accès · non synchronisé"
        }
        return "\(entries.count) accès · synchronisés avec Hermes"
    }

    private var filteredEntries: [VaultEntry] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if search.isEmpty { return entries }
        return entries.filter {
            $0.service.lowercased().contains(search) ||
            $0.username.lowercased().contains(search) ||
            $0.category.lowercased().contains(search) ||
            $0.site.lowercased().contains(search)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 14) {
                    agentBanner
                    searchField
                    VStack(spacing: 10) {
                        ForEach(filteredEntries) { entry in
                            entryCard(entry)
                        }
                    }
                    if filteredEntries.isEmpty {
                        Text("Aucun accès trouvé")
                            .font(.subheadline)
                            .foregroundStyle(Color.orbSecondaryText)
                            .padding(.top, 20)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .background(Color.orbBackground.ignoresSafeArea())
        .sheet(isPresented: $showAddSheet) {
            VaultEntryEditorSheet(entry: nil) { entry in
                store.add(entry)
            } onDelete: { }
        }
        .sheet(item: $editingEntry) { entry in
            VaultEntryEditorSheet(entry: entry) { updated in
                store.update(updated)
            } onDelete: {
                store.delete(entry)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Vault")
                    .font(.system(size: 34, weight: .bold))
                Text(headerSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(Color.orbSecondaryText)
            }
            Spacer()
            OrbHeaderButton(systemName: "plus") { showAddSheet = true }
                .accessibilityLabel("Ajouter un accès")
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    private var agentBanner: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 34, height: 34)
                .background(Color.orbSurfaceElevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("Vault Hermes")
                    .font(.subheadline.weight(.semibold))
                Text("Tes accès sont chiffrés dans le vault local Hermes sur ton VPS et utilisables par l'agent. Ici tu les crées, modifies et supprimes.")
                    .font(.caption)
                    .foregroundStyle(Color.orbSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if let status = store.syncStatus {
                    Text(status)
                        .font(.caption2)
                        .foregroundStyle(Color.orbSecondaryText)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(Color.orbSecondaryText)
            TextField("Rechercher un accès", text: $query)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
    }

    private func entryCard(_ entry: VaultEntry) -> some View {
        let isRevealed = revealed.contains(entry.id)
        return HStack(alignment: .center, spacing: 12) {
            Image(systemName: entry.symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.orbText)
                .frame(width: 42, height: 42)
                .background(Color.orbSurfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.service)
                    .font(.subheadline.weight(.semibold))
                Text(entry.username)
                    .font(.caption)
                    .foregroundStyle(Color.orbSecondaryText)
                    .lineLimit(1)
                if !entry.site.isEmpty {
                    Text(entry.site)
                        .font(.caption2)
                        .foregroundStyle(Color.orbSecondaryText)
                        .lineLimit(1)
                }
                Text(isRevealed ? entry.password : "••••••••••")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(isRevealed ? Color.orbText : Color.orbSecondaryText)
                    .lineLimit(1)
            }
            Spacer(minLength: 2)
            HStack(spacing: 5) {
                Button {
                    withAnimation(.snappy) {
                        if isRevealed {
                            revealed.remove(entry.id)
                        } else {
                            revealed.insert(entry.id)
                        }
                    }
                } label: {
                    Image(systemName: isRevealed ? "eye.slash" : "eye")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.orbText)
                        .frame(width: 30, height: 30)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
                .accessibilityLabel(isRevealed ? "Masquer" : "Afficher")

                Button {
                    UIPasteboard.general.string = entry.password
                    copiedID = entry.id
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 1_500_000_000)
                        if copiedID == entry.id {
                            copiedID = nil
                        }
                    }
                } label: {
                    Image(systemName: copiedID == entry.id ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.orbText)
                        .frame(width: 30, height: 30)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
                .accessibilityLabel("Copier")

                Button {
                    editingEntry = entry
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.orbText)
                        .frame(width: 30, height: 30)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
                .accessibilityLabel("Modifier")
            }
        }
        .padding(14)
        .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
        .contextMenu {
            Button {
                editingEntry = entry
            } label: {
                Label("Modifier", systemImage: "pencil")
            }
            Button(role: .destructive) {
                store.delete(entry)
            } label: {
                Label("Supprimer", systemImage: "trash")
            }
        }
    }
}

struct VaultEntryEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let existing: VaultEntry?
    let onSave: (VaultEntry) -> Void
    let onDelete: () -> Void

    @State private var service: String
    @State private var username: String
    @State private var password: String
    @State private var category: String
    @State private var symbol: String
    @State private var site: String
    @State private var showDeleteConfirm = false

    private let symbols = ["key.fill", "wifi", "envelope.fill", "building.columns.fill", "play.rectangle.fill", "cart.fill"]

    private var isValid: Bool {
        !service.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !password.isEmpty
    }

    init(entry: VaultEntry?, onSave: @escaping (VaultEntry) -> Void, onDelete: @escaping () -> Void) {
        self.existing = entry
        self.onSave = onSave
        self.onDelete = onDelete
        _service = State(initialValue: entry?.service ?? "")
        _username = State(initialValue: entry?.username ?? "")
        _password = State(initialValue: entry?.password ?? "")
        _category = State(initialValue: entry?.category ?? "Général")
        _symbol = State(initialValue: entry?.symbol ?? "key.fill")
        _site = State(initialValue: entry?.site ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Accès") {
                    TextField("Service", text: $service)
                    TextField("Identifiant", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Mot de passe", text: $password)
                    TextField("Site web (optionnel, pour Hermes)", text: $site)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Catégorie", text: $category)
                    Picker("Icône", selection: $symbol) {
                        ForEach(symbols, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                }
                if existing != nil {
                    Section {
                        Button("Supprimer cet accès", role: .destructive) {
                            showDeleteConfirm = true
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? "Nouvel accès" : "Modifier l'accès")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(existing == nil ? "Ajouter" : "Enregistrer") {
                        let trimmedService = service.trimmingCharacters(in: .whitespacesAndNewlines)
                        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
                        let trimmedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedService.isEmpty, !trimmedUser.isEmpty, !password.isEmpty else { return }
                        let entry = VaultEntry(
                            id: existing?.id ?? UUID(),
                            service: trimmedService,
                            username: trimmedUser,
                            password: password,
                            symbol: symbol,
                            category: trimmedCategory.isEmpty ? "Général" : trimmedCategory,
                            site: site.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                        onSave(entry)
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
            .confirmationDialog("Supprimer cet accès ?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) {
                    onDelete()
                    dismiss()
                }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("L'accès sera aussi retiré du vault Hermes sur ton VPS.")
            }
        }
    }
}
