import SwiftUI

struct ChatView: View {
    @AppStorage("agentName") private var agentName = "Orb"
    @AppStorage("agentSymbol") private var agentSymbol = "sparkles"

    @State private var messages: [ChatMessage] = UserDefaults.standard.bool(forKey: "orbChatCleared") ? [] : ChatMessage.samples
    @State private var draft = ""
    @State private var showProfile = LaunchOptions.showProfileInitial
    @State private var showSettings = false
    @State private var isAgentTyping: Bool = LaunchOptions.typingInitial
    @State private var mailboxCursor: Int = UserDefaults.standard.integer(forKey: "orbMailboxCursor")
    @FocusState private var inputFocused: Bool

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(messages) { message in
                        messageRow(message).id(message.id)
                    }
                    if isAgentTyping {
                        typingRow.id("typing")
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.horizontal, 16)
                .padding(.top, 112)
                .padding(.bottom, 92)
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                if !LaunchOptions.topInitial {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: messages.count) { _, _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: isAgentTyping) { _, typing in
                if typing {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("typing", anchor: .bottom)
                    }
                }
            }
            .overlay(alignment: .top) {
                headerOverlay
            }
            .overlay(alignment: .topTrailing) {
                Menu {
                    Button(role: .destructive) {
                        clearChat()
                    } label: {
                        Label("Vider la conversation", systemImage: "trash")
                    }
                    Button {
                        showSettings = true
                    } label: {
                        Label("Réglages", systemImage: "gearshape")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.orbText)
                        .frame(width: 36, height: 36)
                        .background {
                            Circle()
                                .glassEffect(.regular, in: .circle)
                                .allowsHitTesting(false)
                        }
                }
                .accessibilityLabel("Options de la conversation")
                .padding(.top, 14)
                .padding(.trailing, 18)
            }
            .overlay(alignment: .bottom) {
                inputBar
            }
        }
        .background(Color.orbBackground.ignoresSafeArea())
        .task { await mailboxPollingLoop() }
        .sheet(isPresented: $showProfile) {
            AgentProfileView()
        }
        .sheet(isPresented: $showSettings) {
            AgentSettingsView()
        }
    }

    /// Profil flottant au-dessus de la conversation : aucun fond de barre,
    /// seuls l'icône (rond Liquid Glass) et l'étiquette nom/statut
    /// (capsule Liquid Glass) existent. Les messages défilent dessous.
    private var headerOverlay: some View {
        VStack(spacing: 6) {
            Button {
                showProfile = true
            } label: {
                Image(systemName: agentSymbol)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Color.orbText)
                    .frame(width: 46, height: 46)
                    .background {
                        Circle()
                            .glassEffect(.regular, in: .circle)
                            .allowsHitTesting(false)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profil de \(agentName.isEmpty ? "Orb" : agentName)")

            Button {
                showProfile = true
            } label: {
                VStack(spacing: 1) {
                    Text(agentName.isEmpty ? "Orb" : agentName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.orbText)
                    HStack(spacing: 4) {
                        Circle().fill(Color.green).frame(width: 5, height: 5)
                        Text("en ligne")
                            .font(.caption2)
                            .foregroundStyle(Color.orbSecondaryText)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background {
                    Capsule()
                        .glassEffect(.regular, in: .capsule)
                        .allowsHitTesting(false)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profil de \(agentName.isEmpty ? "Orb" : agentName)")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
    }

    private var typingRow: some View {
        HStack {
            TypingBubble()
            Spacer(minLength: 46)
        }
        .frame(maxWidth: .infinity)
    }

    private func messageRow(_ message: ChatMessage) -> some View {
        HStack {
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
            if !message.isUser { Spacer(minLength: 46) }
        }
        .frame(maxWidth: .infinity)
    }

    /// Barre d'envoi flottante : champ et bouton en Liquid Glass,
    /// aucun fond de bandeau derrière — la conversation défile dessous.
    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Message à Orb…", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .focused($inputFocused)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background {
                    Capsule()
                        .fill(.ultraThinMaterial)
                }
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.orbText)
                    .frame(width: 40, height: 40)
                    .background {
                        Circle()
                            .glassEffect(.regular, in: .circle)
                            .allowsHitTesting(false)
                    }
            }
            .buttonStyle(.plain)
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1)
            .accessibilityLabel("Envoyer")
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    private func clearChat() {
        messages.removeAll()
        draft = ""
        isAgentTyping = false
        UserDefaults.standard.set(true, forKey: "orbChatCleared")
        // Purge aussi la mailbox distante déjà lue, pour qu'aucun vieux
        // message ne réapparaisse au prochain passage du polling.
        if let client = OrbPlatformClient.configured() {
            let cursor = mailboxCursor
            Task { await client.ack(after: cursor) }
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
        // La réponse arrive via la mailbox (polling). Filet de sécurité : on
        // coupe la bulle de frappe après 3 minutes sans réponse.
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
            do {
                let result = try await client.pollMessages(after: mailboxCursor, waitSeconds: 20)
                if !result.messages.isEmpty {
                    let formatter = DateFormatter()
                    formatter.dateFormat = "HH:mm"
                    let now = formatter.string(from: Date())
                    for message in result.messages where message.kind != "typing" && !message.text.isEmpty {
                        messages.append(ChatMessage(text: message.text, isUser: false, time: now))
                    }
                    mailboxCursor = result.cursor
                    UserDefaults.standard.set(mailboxCursor, forKey: "orbMailboxCursor")
                    isAgentTyping = false
                    await client.ack(after: result.cursor)
                } else if result.cursor != mailboxCursor {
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

struct TypingBubble: View {
    @State private var bobbing = false

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(Color.orbSecondaryText)
                    .frame(width: 7, height: 7)
                    .offset(y: bobbing ? -3 : 0)
                    .opacity(bobbing ? 1 : 0.4)
                    .animation(
                        .easeInOut(duration: 0.45)
                            .repeatForever(autoreverses: true)
                            .delay(Double(index) * 0.15),
                        value: bobbing
                    )
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .background(Color.orbBubbleAgent, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.orbText.opacity(0.28), radius: 8, x: 0, y: 4)
        .onAppear { bobbing = true }
        .accessibilityLabel("Orb est en train d'écrire")
    }
}
