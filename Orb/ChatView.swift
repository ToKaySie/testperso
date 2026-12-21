import SwiftUI
import UIKit
import Combine

struct ChatView: View {
    @AppStorage("agentName") private var agentName = "Orb"
    @AppStorage("agentSymbol") private var agentSymbol = "sparkles"

    @State private var messages: [ChatMessage] = ChatStore.load()
    @State private var draft = ""
    @State private var showProfile = LaunchOptions.showProfileInitial
    @State private var showSettings = false
    @State private var showClearConfirm = false
    @State private var isPurgingMailbox = false
    @State private var isAgentTyping: Bool = LaunchOptions.typingInitial
    @State private var mailboxCursor: Int = UserDefaults.standard.integer(forKey: "orbMailboxCursor")
    @State private var chatGeneration = 0
    @State private var selectionMode = false
    @State private var selectedIDs: Set<UUID> = []
    @FocusState private var inputFocused: Bool

    private var displayName: String { agentName.isEmpty ? "Orb" : agentName }
    private var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        ZStack(alignment: .top) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        if messages.isEmpty && !isAgentTyping {
                            Text("Écris ton premier message à \(displayName).")
                                .font(.footnote)
                                .foregroundStyle(Color.orbSecondaryText)
                                .padding(.top, 140)
                        }
                        ForEach(messages) { message in
                            messageRow(message).id(message.id)
                        }
                        if isAgentTyping {
                            typingRow.id("typing")
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 124)
                    .padding(.bottom, 8)
                }
                .scrollDismissesKeyboard(.interactively)
                .defaultScrollAnchor(.bottom)
                .onAppear {
                    guard !LaunchOptions.topInitial else { return }
                    scrollToBottom(proxy, animated: false)
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 220_000_000)
                        scrollToBottom(proxy, animated: false)
                    }
                }
                .onChange(of: messages.count) { _, _ in
                    scrollToBottom(proxy, animated: true)
                }
                .onChange(of: isAgentTyping) { _, typing in
                    if typing {
                        scrollToBottom(proxy, animated: true)
                    }
                }
                .onChange(of: inputFocused) { _, focused in
                    if focused {
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 250_000_000)
                            scrollToBottom(proxy, animated: true)
                        }
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if selectionMode {
                        selectionBar
                    } else {
                        inputBar
                    }
                }
            }

            topFade

            headerLayer
        }
        .background(Color.orbBackground.ignoresSafeArea())
        .onChange(of: messages) { _, newValue in
            ChatStore.save(newValue)
        }
        .task { await mailboxPollingLoop() }
        .sheet(isPresented: $showProfile) {
            AgentProfileView()
        }
        .sheet(isPresented: $showSettings) {
            AgentSettingsView()
        }
        .alert("Vider la conversation ?", isPresented: $showClearConfirm) {
            Button("Tout effacer", role: .destructive) { clearChat() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Les messages de cette conversation seront effacés sur cet iPhone.")
        }
    }

    // MARK: - En-tête flottant

    /// Dégradé doux derrière la barre d'état et l'en-tête flottant pour que les
    /// messages qui défilent ne se superposent pas à l'heure ni au profil.
    private var topFade: some View {
        LinearGradient(
            stops: [
                .init(color: Color.orbBackground, location: 0.0),
                .init(color: Color.orbBackground.opacity(0.97), location: 0.58),
                .init(color: Color.orbBackground.opacity(0.0), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 196)
        .frame(maxWidth: .infinity)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }

    /// Profil flottant en overlay Liquid Glass : rond pour l'icône, puis capsule
    /// nom/statut accompagnée du bouton « … » en verre (menu natif UIKit).
    /// Aucun fond rectangulaire, la conversation reste visible derrière.
    private var headerLayer: some View {
        VStack(spacing: 6) {
            Button {
                showProfile = true
            } label: {
                Image(systemName: agentSymbol)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Color.orbText)
                    .frame(width: 46, height: 46)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(.plain)
            .contentShape(Circle())
            .accessibilityLabel("Profil de \(displayName)")

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button {
                    showProfile = true
                } label: {
                    VStack(spacing: 1) {
                        Text(displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.orbText)
                        Text(isAgentTyping ? "écrit…" : "en ligne")
                            .font(.caption2)
                            .foregroundStyle(Color.orbSecondaryText)
                            .contentTransition(.opacity)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .animation(.easeInOut(duration: 0.2), value: isAgentTyping)
                }
                .buttonStyle(.plain)
                .contentShape(Capsule())
                .accessibilityLabel("Profil de \(displayName)")

                OrbMenuButton(
                    systemName: "ellipsis",
                    menu: optionsMenu,
                    accessibilityTitle: "Options de la conversation"
                )
                .frame(width: 44, height: 44)
                Spacer(minLength: 0)
            }
        }
        .padding(.top, 10)
        .frame(maxWidth: .infinity, alignment: .top)
        .zIndex(1)
    }

    private var optionsMenu: UIMenu {
        UIMenu(children: [
            UIAction(
                title: "Rafraîchir les apps",
                image: UIImage(systemName: "arrow.clockwise")
            ) { _ in
                // Lance le raccourci « Refresh PersoStore » (VPN → refresh → VPN off)
                // sans avoir à ouvrir PersoStore soi-même.
                guard let url = URL(string: "shortcuts://run-shortcut?name=Refresh%20PersoStore") else { return }
                UIApplication.shared.open(url)
            },
            UIAction(
                title: "Vider la conversation",
                image: UIImage(systemName: "trash"),
                attributes: .destructive
            ) { _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    showClearConfirm = true
                }
            },
            UIAction(
                title: "Réglages",
                image: UIImage(systemName: "gearshape")
            ) { _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    showSettings = true
                }
            }
        ])
    }

    // MARK: - Messages

    private var typingRow: some View {
        HStack {
            TypingBubble()
            Spacer(minLength: 46)
        }
        .frame(maxWidth: .infinity)
    }

    private func messageRow(_ message: ChatMessage) -> some View {
        let isSelected = selectedIDs.contains(message.id)
        return Group {
            if selectionMode {
                rowContent(message, isSelected: isSelected)
            } else {
                rowContent(message, isSelected: isSelected)
                    .contextMenu {
                        Button {
                            UIPasteboard.general.string = message.text
                        } label: {
                            Label("Copier", systemImage: "doc.on.doc")
                        }
                        Button {
                            enterSelection([message.id])
                        } label: {
                            Label("Sélectionner", systemImage: "checkmark.circle")
                        }
                        Button(role: .destructive) {
                            deleteMessage(message)
                        } label: {
                            Label("Supprimer", systemImage: "trash")
                        }
                    }
            }
        }
        .animation(.snappy(duration: 0.22), value: selectionMode)
    }

    private func rowContent(_ message: ChatMessage, isSelected: Bool) -> some View {
        HStack(spacing: 8) {
            if selectionMode {
                Button {
                    toggleSelection(message.id)
                } label: {
                    ZStack {
                        Circle()
                            .fill(isSelected ? Color.orbText : Color.clear)
                            .frame(width: 26, height: 26)
                        Circle()
                            .strokeBorder(isSelected ? Color.orbText : Color.orbSecondaryText, lineWidth: 1.5)
                            .frame(width: 26, height: 26)
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color.orbBackground)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isSelected ? "Désélectionner" : "Sélectionner")
            }
            if message.isUser { Spacer(minLength: 46) }
            Text(message.text)
                .font(.body)
                .foregroundStyle(message.isUser ? Color.orbBubbleUserText : Color.orbText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    message.isUser ? Color.orbBubbleUser : Color.orbBubbleAgent,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
                .fixedSize(horizontal: false, vertical: true)
                .opacity(selectionMode && !isSelected ? 0.45 : 1)
                .onTapGesture {
                    if selectionMode {
                        toggleSelection(message.id)
                    }
                }
            if !message.isUser && !selectionMode { Spacer(minLength: 46) }
        }
        .frame(maxWidth: .infinity)
    }

    private func enterSelection(_ ids: Set<UUID>) {
        withAnimation(.snappy(duration: 0.22)) {
            selectionMode = true
            selectedIDs = ids
        }
        inputFocused = false
    }

    private func exitSelection() {
        withAnimation(.snappy(duration: 0.22)) {
            selectionMode = false
            selectedIDs = []
        }
    }

    private func toggleSelection(_ id: UUID) {
        withAnimation(.snappy(duration: 0.18)) {
            if selectedIDs.contains(id) {
                selectedIDs.remove(id)
            } else {
                selectedIDs.insert(id)
            }
        }
    }

    private func deleteMessage(_ message: ChatMessage) {
        withAnimation(.snappy(duration: 0.22)) {
            messages.removeAll { $0.id == message.id }
            selectedIDs.remove(message.id)
        }
    }

    private func deleteSelected() {
        withAnimation(.snappy(duration: 0.22)) {
            messages.removeAll { selectedIDs.contains($0.id) }
        }
        exitSelection()
    }

    /// Barre inférieure en mode sélection (remplace la barre d'envoi) : verre liquide natif.
    private var selectionBar: some View {
        HStack(spacing: 10) {
            Button("Annuler") { exitSelection() }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
            Spacer()
            Button(role: .destructive) {
                deleteSelected()
            } label: {
                Label("Supprimer (\(selectedIDs.count))", systemImage: "trash")
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .disabled(selectedIDs.isEmpty)
            .opacity(selectedIDs.isEmpty ? 0.45 : 1)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 6)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: - Barre d'envoi

    /// Barre d'envoi flottante : champ en matériau dépoli et bouton rond en verre
    /// liquide natif. Aucun bandeau opaque derrière — la conversation défile dessous.
    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Message à \(displayName)…", text: $draft)
                .focused($inputFocused)
                .submitLabel(.send)
                .onSubmit { send() }
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().strokeBorder(Color.orbSeparator.opacity(0.7), lineWidth: 0.5))
                }
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.orbText)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .disabled(!canSend)
            .opacity(canSend ? 1 : 0.45)
            .accessibilityLabel("Envoyer")
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 6)
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        if animated {
            withAnimation(.easeOut(duration: 0.22)) {
                proxy.scrollTo("bottom", anchor: .bottom)
            }
        } else {
            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }

    // MARK: - Actions

    private func clearChat() {
        messages.removeAll()
        draft = ""
        isAgentTyping = false
        chatGeneration += 1
        isPurgingMailbox = true
        ChatStore.clear()

        let startCursor = mailboxCursor
        Task { @MainActor in
            defer { isPurgingMailbox = false }
            guard let client = OrbPlatformClient.configured() else { return }
            // Purge la mailbox : on récupère le curseur courant sans rien afficher,
            // puis on acquitte tout pour que les anciens messages ne reviennent pas.
            if let result = try? await client.pollMessages(after: startCursor, waitSeconds: 0) {
                if result.cursor > mailboxCursor {
                    mailboxCursor = result.cursor
                    UserDefaults.standard.set(mailboxCursor, forKey: "orbMailboxCursor")
                }
            }
            await client.ack(after: mailboxCursor)
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let time = formatter.string(from: Date())
        messages.append(ChatMessage(text: text, isUser: true, time: time))
        draft = ""
        let history = messages
        Task { @MainActor in
            if let orbClient = OrbPlatformClient.configured() {
                await sendViaAdapter(client: orbClient, text: text, time: time)
            } else if let client = HermesClient.configured() {
                await streamReply(client: client, history: history, time: time)
            } else {
                await demoReply(for: text, time: time)
            }
        }
    }

    private func sendViaAdapter(client: OrbPlatformClient, text: String, time: String) async {
        isAgentTyping = true
        let sentCount = messages.count
        do {
            try await client.sendMessage(text: text)
        } catch {
            isAgentTyping = false
            messages.append(ChatMessage(
                text: "Je n'arrive pas à joindre Hermes pour le moment. Vérifie la connexion dans mon profil (… ou 🔐).",
                isUser: false,
                time: time
            ))
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000_000)
            if isAgentTyping && messages.count == sentCount {
                isAgentTyping = false
            }
        }
    }

    private func mailboxPollingLoop() async {
        guard let client = OrbPlatformClient.configured() else { return }
        while !Task.isCancelled {
            let generation = chatGeneration
            let wasPurging = isPurgingMailbox
            do {
                let result = try await client.pollMessages(after: mailboxCursor, waitSeconds: 20)
                if generation != chatGeneration || wasPurging || isPurgingMailbox {
                    // La conversation a été vidée pendant le long-poll : on jette
                    // les messages de l'ancienne génération et on acquitte.
                    if result.cursor > mailboxCursor {
                        mailboxCursor = result.cursor
                        UserDefaults.standard.set(mailboxCursor, forKey: "orbMailboxCursor")
                    }
                    await client.ack(after: mailboxCursor)
                    continue
                }
                if !result.messages.isEmpty {
                    let formatter = DateFormatter()
                    formatter.dateFormat = "HH:mm"
                    let now = formatter.string(from: Date())
                    for message in result.messages where message.kind != "typing" && !message.text.isEmpty {
                        messages.append(ChatMessage(text: message.text, isUser: false, time: now))
                    }
                    if result.cursor > mailboxCursor {
                        mailboxCursor = result.cursor
                        UserDefaults.standard.set(mailboxCursor, forKey: "orbMailboxCursor")
                    }
                    isAgentTyping = false
                    await client.ack(after: mailboxCursor)
                } else if result.cursor > mailboxCursor {
                    mailboxCursor = result.cursor
                    UserDefaults.standard.set(mailboxCursor, forKey: "orbMailboxCursor")
                }
            } catch {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
    }

    private func streamReply(client: HermesClient, history: [ChatMessage], time: String) async {
        isAgentTyping = true
        let hermesHistory = Array(history.suffix(30)).map {
            HermesChatMessage(role: $0.isUser ? "user" : "assistant", content: $0.text)
        }
        do {
            var full = ""
            var assistantIndex: Int?
            for try await delta in client.streamChat(history: hermesHistory) {
                full += delta
                if let index = assistantIndex {
                    messages[index].text = full
                } else {
                    messages.append(ChatMessage(text: full, isUser: false, time: time))
                    assistantIndex = messages.count - 1
                    isAgentTyping = false
                }
            }
            if assistantIndex == nil {
                messages.append(ChatMessage(text: "(réponse vide)", isUser: false, time: time))
            }
            isAgentTyping = false
        } catch {
            isAgentTyping = false
            messages.append(ChatMessage(
                text: "Je n'arrive pas à joindre Hermes pour le moment. Vérifie la connexion dans mon profil (… ou 🔐).",
                isUser: false,
                time: time
            ))
        }
    }

    private func demoReply(for text: String, time: String) async {
        let lower = text.lowercased()
        let reply: String
        if lower.contains("planning") || lower.contains("agenda") || lower.contains("emploi du temps") || lower.contains("cours") {
            reply = "Tu peux voir ton planning et ton emploi du temps dans l'onglet Planification 📅"
        } else if lower.contains("mot de passe") || lower.contains("vault") || lower.contains("wifi") || lower.contains("wi‑fi") {
            reply = "Tes accès sont dans le Vault 🔐 Dis-moi lequel tu veux consulter."
        } else {
            reply = "C'est noté ✅ Je m'en occupe."
        }
        isAgentTyping = true
        try? await Task.sleep(nanoseconds: 1_400_000_000)
        messages.append(ChatMessage(text: reply, isUser: false, time: time))
        isAgentTyping = false
    }
}

/// Bulle de frappe style Apple : les 3 points rebondissent l'un après l'autre,
/// seul le point actif change d'opacité/teinte, ombre plus marquée que les messages.
struct TypingBubble: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
            let cycle = 0.90
            let step = cycle / 3.0
            let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle)
            let active = min(2, Int(t / step))
            let progress = (t - Double(active) * step) / step
            let lift = sin(progress * .pi)

            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    let isActive = index == active
                    Circle()
                        .fill(isActive ? Color.orbText : Color.orbSecondaryText)
                        .frame(width: 8, height: 8)
                        .opacity(isActive ? 0.35 + 0.65 * lift : 0.32)
                        .offset(y: isActive ? -4.5 * lift : 0)
                        .scaleEffect(isActive ? 1.0 + 0.18 * lift : 1.0)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(Color.orbBubbleAgent, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: Color.orbText.opacity(0.30), radius: 9, x: 0, y: 5)
        }
        .accessibilityLabel("Orb est en train d'écrire")
    }
}
