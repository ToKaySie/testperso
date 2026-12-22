import SwiftUI
import UIKit
import Combine
import PhotosUI
import UniformTypeIdentifiers
import PDFKit
import QuickLook

struct IdentifiableImage: Identifiable {
    let id = UUID()
    let image: UIImage
}

struct QuickLookItem: Identifiable {
    let id = UUID()
    let url: URL
}

/// Fichier en attente d'envoi (photo compressée ou document), affiché en pastille au-dessus du champ.
struct PendingAttachment: Identifiable {
    let id = UUID()
    let filename: String
    let mimeType: String
    let data: Data
    let preview: UIImage?

    var kind: String {
        if mimeType.hasPrefix("image/") { return "image" }
        if mimeType == "application/pdf" { return "pdf" }
        return "generic"
    }
}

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
    @State private var serverTyping: Bool?
    @State private var isOffline = false
    @State private var selectionMode = false
    @State private var selectedIDs: Set<UUID> = []
    @State private var pendingAttachments: [PendingAttachment] = []
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var showPhotoPicker = false
    @State private var showDocumentPicker = false
    @State private var pdfPreviews: [UUID: UIImage] = [:]
    @State private var fullScreenImage: IdentifiableImage?
    @State private var quickLookItem: QuickLookItem?
    @FocusState private var inputFocused: Bool

    private var displayName: String { agentName.isEmpty ? "Orb" : agentName }
    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !pendingAttachments.isEmpty
    }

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
                    VStack(spacing: 6) {
                        if !pendingAttachments.isEmpty && !selectionMode {
                            attachmentsRow
                        }
                        if selectionMode {
                            selectionBar
                        } else {
                            inputBar
                        }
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
        .photosPicker(
            isPresented: $showPhotoPicker,
            selection: $photoSelection,
            matching: .images
        )
        .onChange(of: photoSelection) { _, items in
            guard !items.isEmpty else { return }
            Task { await loadPhotos(items) }
        }
        .sheet(isPresented: $showDocumentPicker) {
            DocumentPickerSheet { urls in
                loadDocuments(urls)
            }
        }
        .fullScreenCover(item: $fullScreenImage) { item in
            ImageViewer(image: item.image)
        }
        .sheet(item: $quickLookItem) { item in
            QuickLookPreview(url: item.url)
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
                        Text(isAgentTyping ? "écrit…" : (isOffline ? "hors ligne" : "en ligne"))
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
            VStack(alignment: .leading, spacing: 6) {
                if message.attachmentName != nil {
                    if selectionMode {
                        attachmentVisual(message)
                    } else {
                        Button {
                            openViewer(message)
                        } label: {
                            attachmentVisual(message)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Afficher la pièce jointe")
                    }
                }
                if !message.text.isEmpty && message.text != message.attachmentName {
                    messageTextView(message)
                }
            }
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

    /// Texte d'une bulle : Markdown interprété (gras, italique, code, liens)
    /// pour les messages de l'agent ; texte brut pour l'utilisateur.
    private func messageTextView(_ message: ChatMessage) -> Text {
        guard !message.isUser,
              let attributed = try? AttributedString(
                  markdown: message.text,
                  options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
              ) else {
            return Text(message.text)
        }
        return Text(attributed)
    }

    // MARK: - Visuels de pièces jointes

    @ViewBuilder
    private func attachmentVisual(_ message: ChatMessage) -> some View {
        switch message.attachmentKind {
        case "image":
            if let data = message.attachmentData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 210, height: 150)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                genericAttachmentCard(message)
            }
        case "pdf":
            pdfAttachmentCard(message)
        default:
            genericAttachmentCard(message)
        }
    }

    private func pdfAttachmentCard(_ message: ChatMessage) -> some View {
        let title = (message.attachmentName ?? "Document").split(separator: ".").first.map(String.init) ?? "Document"
        return ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.96))
            if let preview = pdfPreviews[message.id] {
                Image(uiImage: preview)
                    .resizable()
                    .scaledToFit()
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(0..<6, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.orbSecondaryText.opacity(0.35))
                            .frame(height: 5)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(spacing: 4) {
                Text("PDF")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.red, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.orbText)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .rotationEffect(.degrees(-8))
            .padding(.horizontal, 34)
        }
        .frame(width: 200, height: 283)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.orbSeparator.opacity(0.6), lineWidth: 0.5)
        )
        .task(id: message.id) {
            loadPDFPreview(message)
        }
    }

    private func loadPDFPreview(_ message: ChatMessage) {
        guard pdfPreviews[message.id] == nil,
              let data = message.attachmentData,
              let document = PDFDocument(data: data),
              let page = document.page(at: 0) else { return }
        let preview = page.thumbnail(of: CGSize(width: 400, height: 566), for: .mediaBox)
        pdfPreviews[message.id] = preview
    }

    private func genericStyle(_ message: ChatMessage) -> (symbol: String, tint: Color, badge: String) {
        let name = (message.attachmentName ?? "").lowercased()
        let mime = message.attachmentMime ?? ""
        let ext = name.split(separator: ".").last.map(String.init) ?? "fichier"
        let badge = ext.uppercased()
        if mime.hasPrefix("image/") || ["jpg", "jpeg", "png", "heic", "gif", "webp"].contains(ext) {
            return ("photo.fill", Color.blue, badge)
        }
        if mime.contains("spreadsheet") || ["csv", "xls", "xlsx", "ods"].contains(ext) {
            return ("tablecells.fill", Color.green, badge)
        }
        if mime.contains("zip") || ["zip", "tar", "gz", "ipa"].contains(ext) {
            return ("archivebox.fill", Color.orange, badge)
        }
        if mime.hasPrefix("audio/") || ["mp3", "wav", "m4a", "aac", "flac"].contains(ext) {
            return ("waveform", Color.purple, badge)
        }
        if mime.hasPrefix("video/") || ["mp4", "mov", "mkv", "webm"].contains(ext) {
            return ("play.rectangle.fill", Color.pink, badge)
        }
        if mime.hasPrefix("text/") || ["txt", "md", "rtf"].contains(ext) {
            return ("doc.text.fill", Color.gray, badge)
        }
        return ("doc.fill", Color.gray, badge)
    }

    private func genericAttachmentCard(_ message: ChatMessage) -> some View {
        let style = genericStyle(message)
        return ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.orbSurfaceElevated)
            Image(systemName: style.symbol)
                .font(.system(size: 84, weight: .regular))
                .foregroundStyle(style.tint.opacity(0.18))
                .offset(x: 62, y: 6)
            HStack(spacing: 10) {
                Image(systemName: style.symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 42, height: 42)
                    .background(style.tint, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(style.badge)
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(style.tint)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(style.tint.opacity(0.16), in: Capsule())
                    Text(message.attachmentName ?? "Fichier")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.orbText)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
        }
        .frame(width: 220, height: 118)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// Ouvre le visualiseur natif pour une pièce jointe : plein écran pour les
    /// images, QuickLook (Aperçu rapide Apple) pour les PDF et les autres fichiers.
    private func openViewer(_ message: ChatMessage) {
        guard let data = message.attachmentData else { return }
        if message.attachmentKind == "image", let image = UIImage(data: data) {
            fullScreenImage = IdentifiableImage(image: image)
            return
        }
        guard let url = writeTempFile(message, data: data) else { return }
        quickLookItem = QuickLookItem(url: url)
    }

    private func writeTempFile(_ message: ChatMessage, data: Data) -> URL? {
        let rawName = message.attachmentName ?? "fichier"
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._- "))
        let safeName = String(rawName.map { $0.unicodeScalars.allSatisfy { allowed.contains($0) } ? $0 : "_" })
        let name = safeName.isEmpty ? "fichier" : safeName
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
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
    private var attachmentsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(pendingAttachments) { attachment in
                    HStack(spacing: 6) {
                        if let preview = attachment.preview {
                            Image(uiImage: preview)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 26, height: 26)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        } else {
                            Image(systemName: "doc.fill")
                                .font(.caption)
                                .foregroundStyle(Color.orbText)
                        }
                        Text(attachment.filename)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Color.orbText)
                            .lineLimit(1)
                            .frame(maxWidth: 120, alignment: .leading)
                        Button {
                            pendingAttachments.removeAll { $0.id == attachment.id }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(Color.orbSecondaryText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Retirer la pièce jointe")
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background {
                        Capsule()
                            .fill(.ultraThinMaterial)
                            .overlay(Capsule().strokeBorder(Color.orbSeparator.opacity(0.7), lineWidth: 0.5))
                    }
                }
            }
            .padding(.horizontal, 14)
        }
        .frame(maxHeight: 40)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var inputBar: some View {
        HStack(spacing: 4) {
            OrbMenuButton(
                systemName: "paperclip",
                menu: attachmentMenu,
                accessibilityTitle: "Joindre",
                size: 36,
                isGlass: false
            )
            .frame(width: 36, height: 36)

            TextField("Message à \(displayName)…", text: $draft)
                .focused($inputFocused)
                .submitLabel(.send)
                .onSubmit { send() }
                .frame(minHeight: 36)

            if canSend {
                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color.orbBubbleUserText)
                        .frame(width: 32, height: 32)
                        .background(Color.orbBubbleUser, in: Circle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 2)
                .transition(.scale.combined(with: .opacity))
                .accessibilityLabel("Envoyer")
            }
        }
        .padding(4)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().strokeBorder(Color.orbSeparator.opacity(0.7), lineWidth: 0.5))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .animation(.snappy(duration: 0.18), value: canSend)
    }

    private var attachmentMenu: UIMenu {
        UIMenu(children: [
            UIAction(
                title: "Photothèque",
                image: UIImage(systemName: "photo.on.rectangle")
            ) { _ in
                showPhotoPicker = true
            },
            UIAction(
                title: "Choisir un fichier",
                image: UIImage(systemName: "folder")
            ) { _ in
                showDocumentPicker = true
            }
        ])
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
        let attachments = pendingAttachments
        guard !text.isEmpty || !attachments.isEmpty else { return }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let time = formatter.string(from: Date())
        let attachmentLabel = attachments.isEmpty
            ? nil
            : (attachments.count == 1 ? attachments[0].filename : "\(attachments.count) pièces jointes")
        let displayText = text.isEmpty ? (attachmentLabel ?? "") : text
        let firstAttachment = attachments.first
        messages.append(ChatMessage(
            text: displayText,
            isUser: true,
            time: time,
            attachmentName: attachmentLabel,
            attachmentKind: firstAttachment?.kind,
            attachmentMime: firstAttachment?.mimeType,
            attachmentData: firstAttachment?.data
        ))
        draft = ""
        pendingAttachments = []
        photoSelection = []
        let history = messages
        let payloads = attachments.map {
            OrbAttachmentPayload(filename: $0.filename, mimeType: $0.mimeType, dataBase64: $0.data.base64EncodedString())
        }
        Task { @MainActor in
            if let orbClient = OrbPlatformClient.configured() {
                await sendViaAdapter(client: orbClient, text: displayText, time: time, attachments: payloads)
            } else if let client = HermesClient.configured() {
                await streamReply(client: client, history: history, time: time)
            } else {
                await demoReply(for: displayText, time: time)
            }
        }
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) async {
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data),
                  let jpeg = compressedJPEG(image) else { continue }
            let stamp = Int(Date().timeIntervalSince1970)
            pendingAttachments.append(PendingAttachment(
                filename: "photo-\(stamp).jpg",
                mimeType: "image/jpeg",
                data: jpeg,
                preview: image
            ))
        }
        photoSelection = []
    }

    private func loadDocuments(_ urls: [URL]) {
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), data.count <= 8 * 1024 * 1024 else { continue }
            let type = UTType(filenameExtension: url.pathExtension)
            pendingAttachments.append(PendingAttachment(
                filename: url.lastPathComponent,
                mimeType: type?.preferredMIMEType ?? "application/octet-stream",
                data: data,
                preview: nil
            ))
        }
    }

    private func compressedJPEG(_ image: UIImage) -> Data? {
        let maxDimension: CGFloat = 1600
        let size = image.size
        let scale = max(size.width, size.height) > maxDimension
            ? maxDimension / max(size.width, size.height)
            : 1
        guard scale < 1 else { return image.jpegData(compressionQuality: 0.8) }
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
        return resized.jpegData(compressionQuality: 0.8)
    }

    private func sendViaAdapter(client: OrbPlatformClient, text: String, time: String, attachments: [OrbAttachmentPayload] = []) async {
        isAgentTyping = true
        let sentCount = messages.count
        do {
            try await client.sendMessage(text: text, attachments: attachments)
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
            if serverTyping == nil && isAgentTyping && messages.count == sentCount {
                isAgentTyping = false
            }
        }
    }

    /// Ajoute un message entrant (texte simple ou avec pièces jointes de l'agent).
    private func appendIncoming(_ message: MailboxMessage, time: String) {
        let attachments = message.attachments ?? []
        guard !attachments.isEmpty else {
            messages.append(ChatMessage(text: message.text, isUser: false, time: time))
            return
        }
        for (index, attachment) in attachments.enumerated() {
            let mime = attachment.mimeType ?? ""
            let kind: String
            if mime.hasPrefix("image/") {
                kind = "image"
            } else if mime == "application/pdf" {
                kind = "pdf"
            } else {
                kind = "generic"
            }
            var data: Data?
            if let encoded = attachment.dataBase64, let decoded = Data(base64Encoded: encoded) {
                data = decoded
                if kind == "image", let image = UIImage(data: decoded), let jpeg = compressedJPEG(image) {
                    data = jpeg
                }
            }
            let text = index == 0 ? message.text : attachment.filename
            messages.append(ChatMessage(
                text: text,
                isUser: false,
                time: time,
                attachmentName: attachment.filename,
                attachmentKind: kind,
                attachmentMime: mime.isEmpty ? nil : mime,
                attachmentData: data
            ))
        }
    }

    private func mailboxPollingLoop() async {
        guard let client = OrbPlatformClient.configured() else { return }
        while !Task.isCancelled {
            let generation = chatGeneration
            let wasPurging = isPurgingMailbox
            do {
                let result = try await client.pollMessages(after: mailboxCursor, waitSeconds: 20, typing: serverTyping)
                isOffline = false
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
                    if UIApplication.shared.applicationState == .background {
                        OrbNotifications.notify(result.messages)
                    }
                    let formatter = DateFormatter()
                    formatter.dateFormat = "HH:mm"
                    let now = formatter.string(from: Date())
                    for message in result.messages where message.kind != "typing" && (!message.text.isEmpty || !(message.attachments ?? []).isEmpty) {
                        appendIncoming(message, time: now)
                    }
                    if result.cursor > mailboxCursor {
                        mailboxCursor = result.cursor
                        UserDefaults.standard.set(mailboxCursor, forKey: "orbMailboxCursor")
                    }
                    isAgentTyping = result.typing ?? false
                    await client.ack(after: mailboxCursor)
                } else {
                    if result.cursor > mailboxCursor {
                        mailboxCursor = result.cursor
                        UserDefaults.standard.set(mailboxCursor, forKey: "orbMailboxCursor")
                    }
                    // Sans changement côté serveur, on garde les points affichés à l'envoi.
                    if let typing = result.typing, typing || serverTyping == true {
                        isAgentTyping = typing
                    }
                }
                serverTyping = result.typing
            } catch {
                if !Task.isCancelled { isOffline = true }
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

/// Visionneuse plein écran pour les images jointes (zoom pincement, tap pour fermer).
struct ImageViewer: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage
    @State private var zoomed = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .scaleEffect(zoomed ? 2.5 : 1)
                .animation(.snappy(duration: 0.25), value: zoomed)
                .onTapGesture(count: 2) { zoomed.toggle() }
                .onTapGesture { dismiss() }
            VStack {
                Spacer()
                Button("Fermer") { dismiss() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 28)
            }
        }
    }
}

/// Aperçu rapide natif Apple (QuickLook) pour PDF et documents.
struct QuickLookPreview: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        controller.currentPreviewItemIndex = 0
        return controller
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL

        init(url: URL) {
            self.url = url
        }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as QLPreviewItem
        }
    }
}

/// Sélecteur de documents (Fichiers) présenté en feuille.
struct DocumentPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onPick: ([URL]) -> Void

    var body: some View {
        DocumentPicker { urls in
            onPick(urls)
            dismiss()
        }
    }
}

struct DocumentPicker: UIViewControllerRepresentable {
    let onPick: ([URL]) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let controller = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.item], asCopy: true)
        controller.allowsMultipleSelection = true
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: ([URL]) -> Void

        init(onPick: @escaping ([URL]) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(urls)
        }
    }
}

/// Bulle de frappe façon Messages : trois petits points dont l'opacité pulse en décalé.
struct TypingBubble: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { index in
                    let phase = (time / 1.2 - Double(index) * 0.16).truncatingRemainder(dividingBy: 1)
                    let pulse = phase < 0.5 ? sin(phase * 2 * .pi) : 0
                    Circle()
                        .fill(Color.orbSecondaryText)
                        .frame(width: 7, height: 7)
                        .opacity(0.35 + 0.4 * pulse)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(Color.orbBubbleAgent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .accessibilityLabel("Orb est en train d'écrire")
    }
}
