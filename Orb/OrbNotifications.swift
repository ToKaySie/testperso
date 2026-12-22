import BackgroundTasks
import UIKit
import UserNotifications

/// Notifications locales : sans compte Apple payant il n'y a pas de push distant,
/// l'app interroge donc la mailbox elle-même quand iOS la laisse tourner.
final class OrbNotifications: NSObject, UNUserNotificationCenterDelegate {
    static let shared = OrbNotifications()
    static let refreshTaskID = "com.perso.orb.refresh"
    static let openMessages = Notification.Name("orbOpenMessages")

    private static let notifiedKey = "orbNotifiedCursor"
    private var graceTask: Task<Void, Never>?

    func start() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func scheduleRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: refreshTaskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func notify(_ messages: [MailboxMessage]) {
        let notified = UserDefaults.standard.integer(forKey: notifiedKey)
        let fresh = messages.filter { $0.seq > notified && $0.kind != "typing" }
        guard let last = fresh.last else { return }
        UserDefaults.standard.set(last.seq, forKey: notifiedKey)
        for message in fresh.suffix(5) {
            let content = UNMutableNotificationContent()
            content.title = "Orb"
            content.body = preview(message)
            content.sound = .default
            content.threadIdentifier = "orb"
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "orb-\(message.seq)", content: content, trigger: nil)
            )
        }
    }

    private static func preview(_ message: MailboxMessage) -> String {
        if message.text.isEmpty {
            return message.attachments?.first?.filename ?? "Nouveau message"
        }
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let plain = (try? AttributedString(markdown: message.text, options: options))
            .map { String($0.characters) } ?? message.text
        return String(plain.prefix(240))
    }

    /// Ni acquittement ni avance du curseur de la conversation : les messages
    /// restent sur le serveur jusqu'à ce que l'app les affiche.
    static func checkMailbox(waitSeconds: Int = 0) async {
        guard let client = OrbPlatformClient.configured() else { return }
        let after = max(
            UserDefaults.standard.integer(forKey: "orbMailboxCursor"),
            UserDefaults.standard.integer(forKey: notifiedKey)
        )
        guard let result = try? await client.pollMessages(after: after, waitSeconds: waitSeconds) else { return }
        notify(result.messages)
    }

    /// Les quelques secondes qu'iOS accorde après la sortie de l'app.
    @MainActor
    func watchAfterLeaving() {
        graceTask?.cancel()
        var id = UIBackgroundTaskIdentifier.invalid
        let finish = {
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
        id = UIApplication.shared.beginBackgroundTask {
            self.graceTask?.cancel()
            finish()
        }
        graceTask = Task { @MainActor in
            while !Task.isCancelled && UIApplication.shared.backgroundTimeRemaining > 8 {
                await Self.checkMailbox(waitSeconds: 5)
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            finish()
        }
    }

    @MainActor
    func becameActive() {
        graceTask?.cancel()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        await MainActor.run {
            NotificationCenter.default.post(name: Self.openMessages, object: nil)
        }
    }
}
