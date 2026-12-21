import SwiftUI
import Combine

struct ChatView: View {
    @AppStorage("agentName") private var agentName = "Orb"
    @AppStorage("agentSymbol") private var agentSymbol = "sparkles"

    @State private var messages: [ChatMessage] = ChatStore.load()
    @State private var draft = ""
    @State private var showProfile = LaunchOptions.showProfileInitial
    @State private var showSettings = false
    @State private var showClearConfirm = false
    @State private var showOptions = false
    @State private var optionsOpenedAt = Date.distantPast
    @State private var isPurgingMailbox = false
    @State private var isAgentTyping: Bool = LaunchOptions.typingInitial
    @State private var mailboxCursor: Int = UserDefaults.standard.integer(forKey: "orbMailboxCursor")
    @State private var chatGeneration = 0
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
                    inputBar
                }
            }

            topFade

            headerLayer

            if showOptions {
                optionsOverlay
            }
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
        .confirmationDialog("Vider la conversation ?", isPresented: $showClearConfirm, titleVisibility: .visible) {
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

    /// Profil flottant en overlay Liquid Glass : ligne avatar centré + bouton
    /// « … » en verre à droite, puis capsule nom/statut. Aucun fond rectangulaire,
    /// la conversation reste visible derrière.
    private var headerLayer: some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                Color.clear
                    .frame(width: 36, height: 36)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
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
                Spacer(minLength: 0)
                OrbHeaderButton(systemName: "ellipsis") {
                    optionsOpenedAt = Date()
                    withAnimation(.snappy(duration: 0.2)) {
                        showOptions.toggle()
                    }
                }
                .accessibilityLabel("Options de la conversation")
            }
            .padding(.horizontal, 18)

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
        }
        .padding(.top, 10)
        .frame(maxWidth: .infinity, alignment: .top)
        .zIndex(1)
    }

    private var optionsOverlay: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.06)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    // Ignore le tout premier tap qui vient d'ouvrir le menu (sinon
                    // le voile se referme dans la même interaction).
                    guard Date().timeIntervalSince(optionsOpenedAt) > 0.35 else { return }
                    withAnimation(.easeOut(duration: 0.15)) {
                        showOptions = false
                    }
                }

            VStack(spacing: 0) {
                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        showOptions = false
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        showClearConfirm = true
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "trash")
                            .frame(width: 20)
                        Text("Vider la conversation")
                        Spacer(minLength: 0)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.orbText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Divider().overlay(Color.orbSeparator)

                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        showOptions = false
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        showSettings = true
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "gearshape")
                            .frame(width: 20)
                        Text("Réglages")
                        Spacer(minLength: 0)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.orbText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .frame(width: 218)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.top, 58)
            .padding(.trailing, 18)
            .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .topTrailing)))
        }
        .zIndex(10)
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
