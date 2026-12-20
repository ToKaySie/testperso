import SwiftUI
import UIKit

struct VaultView: View {
    @State private var entries: [VaultEntry] = VaultEntry.samples
    @State private var query = ""
    @State private var revealed: Set<UUID> = []
    @State private var copiedID: UUID?
    @State private var showAddSheet = false

    private var filteredEntries: [VaultEntry] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if search.isEmpty { return entries }
        return entries.filter {
            $0.service.lowercased().contains(search) ||
            $0.username.lowercased().contains(search) ||
            $0.category.lowercased().contains(search)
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
            AddVaultEntrySheet { entry in
                entries.append(entry)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Vault")
                    .font(.system(size: 34, weight: .bold))
                Text("\(entries.count) accès · lisibles par Orb")
                    .font(.subheadline)
                    .foregroundStyle(Color.orbSecondaryText)
            }
            Spacer()
            OrbHeaderButton(systemName: "plus") { showAddSheet = true }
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
                Text("Accès agent IA")
                    .font(.subheadline.weight(.semibold))
                Text("Orb peut consulter et utiliser ces accès quand tu le lui demandes.")
                    .font(.caption)
                    .foregroundStyle(Color.orbSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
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
                Text(isRevealed ? entry.password : "••••••••••")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(isRevealed ? Color.orbText : Color.orbSecondaryText)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            HStack(spacing: 6) {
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
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.orbText)
                        .frame(width: 32, height: 32)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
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
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.orbText)
                        .frame(width: 32, height: 32)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Copier")
            }
        }
        .padding(14)
        .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
    }
}

struct AddVaultEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (VaultEntry) -> Void

    @State private var service = ""
    @State private var username = ""
    @State private var password = ""
    @State private var category = "Général"
    @State private var symbol = "key.fill"

    private let symbols = ["key.fill", "wifi", "envelope.fill", "building.columns.fill", "play.rectangle.fill", "cart.fill"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Accès") {
                    TextField("Service", text: $service)
                    TextField("Identifiant", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Mot de passe", text: $password)
                    TextField("Catégorie", text: $category)
                    Picker("Icône", selection: $symbol) {
                        ForEach(symbols, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                }
            }
            .navigationTitle("Nouvel accès")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") {
                        let trimmed = service.trimmingCharacters(in: .whitespacesAndNewlines)
                        let entry = VaultEntry(
                            service: trimmed.isEmpty ? "Nouvel accès" : trimmed,
                            username: username,
                            password: password.isEmpty ? "motdepasse" : password,
                            symbol: symbol,
                            category: category
                        )
                        onSave(entry)
                        dismiss()
                    }
                }
            }
        }
    }
}
