import SwiftUI

struct ChatView: View {
    @AppStorage("agentName") private var agentName = "Orb"
    @AppStorage("agentStatus") private var agentStatus = "en ligne"
    @AppStorage("agentSymbol") private var agentSymbol = "sparkles"

    @State private var messages: [ChatMessage] = ChatMessage.samples
    @State private var draft = ""
    @State private var showProfile = LaunchOptions.showProfileInitial
    @FocusState private var inputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(Color.orbSeparator)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        Text("Aujourd'hui · 09:41")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Color.orbSecondaryText)
                            .padding(.top, 12)
                            .padding(.bottom, 4)
                        ForEach(messages) { message in
                            messageRow(message).id(message.id)
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
                .scrollDismissesKeyboard(.interactively)
                .onAppear { proxy.scrollTo("bottom", anchor: .bottom) }
                .onChange(of: messages.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
            }
            inputBar
        }
        .background(Color.orbBackground.ignoresSafeArea())
        .sheet(isPresented: $showProfile) {
            AgentProfileView()
        }
    }

    private var header: some View {
        ZStack(alignment: .topTrailing) {
            Button {
                showProfile = true
            } label: {
                VStack(spacing: 6) {
                    OrbAvatar(symbol: agentSymbol, size: 56)
                    Text(agentName.isEmpty ? "Orb" : agentName)
                        .font(.headline.weight(.semibold))
                    HStack(spacing: 5) {
                        Circle().fill(Color.green).frame(width: 6, height: 6)
                        Text(agentStatus.isEmpty ? "en ligne" : agentStatus)
                            .font(.caption)
                            .foregroundStyle(Color.orbSecondaryText)
                    }
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profil de \(agentName.isEmpty ? "Orb" : agentName)")

            OrbHeaderButton(systemName: "ellipsis") {
                showProfile = true
            }
            .accessibilityLabel("Plus d'options")
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(Color.orbBackground)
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

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Message à Orb…", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .focused($inputFocused)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(Color.orbSurface, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.orbSeparator, lineWidth: 0.5))
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.orbBubbleUserText)
                    .frame(width: 40, height: 40)
                    .background(Color.orbBubbleUser, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1)
            .accessibilityLabel("Envoyer")
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(Color.orbBackground)
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let time = formatter.string(from: Date())
        messages.append(ChatMessage(text: text, isUser: true, time: time))
        draft = ""
        let lower = text.lowercased()
        let reply: String
        if lower.contains("planning") || lower.contains("agenda") || lower.contains("emploi du temps") || lower.contains("cours") {
            reply = "Tu peux voir ton planning et ton emploi du temps dans l'onglet Planification 📅"
        } else if lower.contains("mot de passe") || lower.contains("vault") || lower.contains("wifi") || lower.contains("wi‑fi") {
            reply = "Tes accès sont dans le Vault 🔐 Dis-moi lequel tu veux consulter."
        } else {
            reply = "C'est noté ✅ Je m'en occupe."
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            messages.append(ChatMessage(text: reply, isUser: false, time: time))
        }
    }
}
