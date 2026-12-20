import Foundation

struct ChatMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isUser: Bool
    let time: String

    static let samples: [ChatMessage] = [
        ChatMessage(text: "Bonjour Nathan 👋 Je suis Orb, ton agent personnel. Que puis-je faire pour toi ?", isUser: false, time: "09:38"),
        ChatMessage(text: "Montre-moi mon planning de la semaine.", isUser: true, time: "09:39"),
        ChatMessage(text: "Cette semaine : dentiste mardi à 14:30, sport mercredi à 08:00, appel projet jeudi à 10:00 et brunch dimanche à 11:00.", isUser: false, time: "09:39"),
        ChatMessage(text: "Ajoute « Courses » samedi à 10:00.", isUser: true, time: "09:40"),
        ChatMessage(text: "C'est ajouté dans Planification pour samedi à 10:00 ✅", isUser: false, time: "09:40"),
        ChatMessage(text: "Et mon mot de passe Wi‑Fi ?", isUser: true, time: "09:41"),
        ChatMessage(text: "Il est dans le Vault : Wi‑Fi Maison. Je peux te le copier si tu veux.", isUser: false, time: "09:41")
    ]
}

struct PlanEvent: Identifiable, Hashable {
    let id = UUID()
    var title: String
    var weekday: Int
    var hour: Int
    var minute: Int
    var symbol: String
    var repeatDaily: Bool = false

    var timeLabel: String {
        String(format: "%02d:%02d", hour, minute)
    }

    var sortValue: Int {
        hour * 60 + minute
    }

    static let samples: [PlanEvent] = [
        PlanEvent(title: "Réveil", weekday: 0, hour: 7, minute: 30, symbol: "sun.max.fill", repeatDaily: true),
        PlanEvent(title: "Méditation", weekday: 0, hour: 9, minute: 0, symbol: "brain.head.profile"),
        PlanEvent(title: "Point projet", weekday: 0, hour: 14, minute: 0, symbol: "laptopcomputer"),
        PlanEvent(title: "Dentiste", weekday: 1, hour: 14, minute: 30, symbol: "cross.case.fill"),
        PlanEvent(title: "Sport", weekday: 2, hour: 8, minute: 0, symbol: "figure.run"),
        PlanEvent(title: "Courses", weekday: 2, hour: 18, minute: 30, symbol: "cart.fill"),
        PlanEvent(title: "Appel projet", weekday: 3, hour: 10, minute: 0, symbol: "phone.fill"),
        PlanEvent(title: "Déjeuner équipe", weekday: 4, hour: 12, minute: 30, symbol: "fork.knife"),
        PlanEvent(title: "Ménage", weekday: 5, hour: 10, minute: 0, symbol: "house.fill"),
        PlanEvent(title: "Brunch", weekday: 6, hour: 11, minute: 0, symbol: "cup.and.saucer.fill"),
        PlanEvent(title: "Journal du soir", weekday: 0, hour: 21, minute: 30, symbol: "book.closed.fill", repeatDaily: true)
    ]
}

struct VaultEntry: Identifiable, Hashable {
    let id = UUID()
    var service: String
    var username: String
    var password: String
    var symbol: String
    var category: String

    static let samples: [VaultEntry] = [
        VaultEntry(service: "Wi‑Fi Maison", username: "orb-maison", password: "Lune-2026-Maison!", symbol: "wifi", category: "Réseau"),
        VaultEntry(service: "Netflix", username: "nathan@icloud.com", password: "Orb-Cinema-42", symbol: "play.rectangle.fill", category: "Divertissement"),
        VaultEntry(service: "Banque", username: "nathan.m", password: "Vault-Banque-9081", symbol: "building.columns.fill", category: "Finance"),
        VaultEntry(service: "Boîte mail pro", username: "nathan@perso.dev", password: "Mail-Orb-7731", symbol: "envelope.fill", category: "Travail")
    ]
}

enum PlanningMode: String {
    case week
    case day
}

enum OrbCalendar {
    static let dayNames = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"]
    static let dayFullNames = ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche"]

    static var todayIndex: Int {
        let weekday = Calendar.current.component(.weekday, from: Date())
        return (weekday + 5) % 7
    }

    static var weekDates: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let monday = calendar.date(byAdding: .day, value: -todayIndex, to: today) ?? today
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }
    }

    static func dayNumber(for index: Int) -> String {
        let dates = weekDates
        guard index >= 0, index < dates.count else { return "" }
        return "\(Calendar.current.component(.day, from: dates[index]))"
    }

    static func fullDateLabel(for index: Int) -> String {
        let dates = weekDates
        guard index >= 0, index < dates.count else { return dayFullNames[index] }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "EEEE d MMMM"
        let label = formatter.string(from: dates[index])
        return label.prefix(1).uppercased() + label.dropFirst()
    }

    static func upcomingLabel(weekday: Int, today: Int = OrbCalendar.todayIndex) -> String {
        let offset = (weekday - today + 7) % 7
        switch offset {
        case 0: return "Aujourd'hui"
        case 1: return "Demain"
        default: return dayFullNames[weekday]
        }
    }
}

enum LaunchOptions {
    static var initialTab: Int {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-tab"), index + 1 < args.count, let value = Int(args[index + 1]) {
            return min(max(value, 0), 2)
        }
        return 0
    }

    static var initialPlanMode: PlanningMode {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-plan"), index + 1 < args.count {
            return args[index + 1] == "day" ? .day : .week
        }
        return .week
    }
}
