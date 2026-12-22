import Foundation

struct ChatMessage: Identifiable, Equatable, Codable {
    let id: UUID
    var text: String
    let isUser: Bool
    let time: String
    /// Nom du fichier joint (affiché dans la bulle), nil pour un message texte simple.
    var attachmentName: String? = nil
    /// Catégorie du visuel : "image", "pdf" ou "generic".
    var attachmentKind: String? = nil
    var attachmentMime: String? = nil
    /// Données à afficher (image compressée ou PDF), nil pour un visuel générique.
    var attachmentData: Data? = nil

    init(id: UUID = UUID(), text: String, isUser: Bool, time: String, attachmentName: String? = nil, attachmentKind: String? = nil, attachmentMime: String? = nil, attachmentData: Data? = nil) {
        self.id = id
        self.text = text
        self.isUser = isUser
        self.time = time
        self.attachmentName = attachmentName
        self.attachmentKind = attachmentKind
        self.attachmentMime = attachmentMime
        self.attachmentData = attachmentData
    }

    static let samples: [ChatMessage] = [
        ChatMessage(text: "Bonjour Nathan 👋 Je suis Orb, ton agent personnel. Que puis-je faire pour toi ?", isUser: false, time: "09:38"),
        ChatMessage(text: "Montre-moi mon planning de la semaine.", isUser: true, time: "09:39"),
        ChatMessage(text: "Cette semaine : dentiste mardi à 14:30, sport mercredi à 08:00, appel projet jeudi à 10:00 et brunch dimanche à 11:00.", isUser: false, time: "09:39"),
        ChatMessage(text: "Ajoute « Courses » samedi à 10:00.", isUser: true, time: "09:40"),
        ChatMessage(text: "C'est ajouté dans Planification pour samedi à 10:00 ✅", isUser: false, time: "09:40"),
        ChatMessage(text: "Et mon mot de passe Wi‑Fi ?", isUser: true, time: "09:41"),
        ChatMessage(text: "Il est dans le Vault : Wi‑Fi Maison. Je peux te le copier si tu veux.", isUser: false, time: "09:41"),
        ChatMessage(text: "Et pour aujourd'hui, tu me rappelles l'ordre ?", isUser: true, time: "09:42"),
        ChatMessage(text: "Bien sûr : 07:30 réveil, 09:00 travail personnel à la bibliothèque, 10:30 révisions, 11:00 brunch, 14:00 projet personnel, 17:00 sport, 21:30 journal du soir.", isUser: false, time: "09:42"),
        ChatMessage(text: "Parfait. Il me reste quoi comme devoirs cette semaine ?", isUser: true, time: "09:43"),
        ChatMessage(text: "Lecture guidée pour lundi 09:00, exercices de maths jeudi 18:00 et rapport de TP vendredi 18:00.", isUser: false, time: "09:43"),
        ChatMessage(text: "Tu peux me rappeler l'adresse de la bibliothèque ?", isUser: true, time: "09:44"),
        ChatMessage(text: "C'est celle que tu as enregistrée : 12 rue des Lilas.", isUser: false, time: "09:44"),
        ChatMessage(text: "Note-le dans mes tâches pour demain matin.", isUser: true, time: "09:45"),
        ChatMessage(text: "C'est ajouté : bibliothèque demain matin avant 09:00 ✅", isUser: false, time: "09:45"),
        ChatMessage(text: "Et mon emploi du temps de demain ?", isUser: true, time: "09:46"),
        ChatMessage(text: "Demain : Algorithmique 08:00–10:00 en amphi A, puis Mathématiques en TD de 10:15 à 12:15 en salle 204.", isUser: false, time: "09:46"),
        ChatMessage(text: "Super. Je dois aussi passer à la banque.", isUser: true, time: "09:47"),
        ChatMessage(text: "Je te l'ajoute jeudi à 12:00, entre l'appel projet et le déjeuner d'équipe.", isUser: false, time: "09:47"),
        ChatMessage(text: "Merci ! Autre chose : mon mot de passe Netflix ?", isUser: true, time: "09:48"),
        ChatMessage(text: "Il est dans le Vault, entrée Netflix. Tu veux que je te le copie ?", isUser: false, time: "09:48"),
        ChatMessage(text: "Non, laisse-le masqué.", isUser: true, time: "09:49"),
        ChatMessage(text: "Noté 🔐 Je ne l'affiche pas dans la conversation.", isUser: false, time: "09:49"),
        ChatMessage(text: "Rappelle-moi juste : sport mercredi ?", isUser: true, time: "09:50"),
        ChatMessage(text: "Oui, mercredi à 08:00. Pense à prendre ta gourde.", isUser: false, time: "09:50"),
        ChatMessage(text: "Parfait, je crois qu'on a fait le tour.", isUser: true, time: "09:51"),
        ChatMessage(text: "Bonne journée Nathan ☀️ Je suis là dès que tu as besoin.", isUser: false, time: "09:51")
    ]
}

struct PlanEvent: Identifiable, Hashable, Codable {
    let id: UUID
    var title: String
    var weekday: Int
    var hour: Int
    var minute: Int
    var symbol: String
    var repeatDaily: Bool = false

    init(id: UUID = UUID(), title: String, weekday: Int, hour: Int, minute: Int, symbol: String, repeatDaily: Bool = false) {
        self.id = id
        self.title = title
        self.weekday = weekday
        self.hour = hour
        self.minute = minute
        self.symbol = symbol
        self.repeatDaily = repeatDaily
    }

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

struct VaultEntry: Identifiable, Hashable, Codable {
    let id: UUID
    var service: String
    var username: String
    var password: String
    var symbol: String
    var category: String
    var site: String

    init(id: UUID = UUID(), service: String, username: String, password: String, symbol: String, category: String, site: String = "") {
        self.id = id
        self.service = service
        self.username = username
        self.password = password
        self.symbol = symbol
        self.category = category
        self.site = site
    }

    static let samples: [VaultEntry] = [
        VaultEntry(service: "Wi‑Fi Maison", username: "orb-maison", password: "Lune-2026-Maison!", symbol: "wifi", category: "Réseau"),
        VaultEntry(service: "Netflix", username: "nathan@icloud.com", password: "Orb-Cinema-42", symbol: "play.rectangle.fill", category: "Divertissement"),
        VaultEntry(service: "Banque", username: "nathan.m", password: "Vault-Banque-9081", symbol: "building.columns.fill", category: "Finance"),
        VaultEntry(service: "Boîte mail pro", username: "nathan@perso.dev", password: "Mail-Orb-7731", symbol: "envelope.fill", category: "Travail")
    ]
}

enum ScheduleKind: String, CaseIterable, Codable {
    case cours = "Cours"
    case td = "TD"
    case tp = "TP"
    case devoir = "Devoir"
    case examen = "Examen"
    case personnel = "Personnel"

    var symbol: String {
        switch self {
        case .cours: return "book.fill"
        case .td: return "pencil.and.list.clipboard"
        case .tp: return "flask.fill"
        case .devoir: return "doc.text.fill"
        case .examen: return "checkmark.seal.fill"
        case .personnel: return "person.fill"
        }
    }
}

struct ScheduleBlock: Identifiable, Hashable, Codable {
    let id: UUID
    var title: String
    var weekday: Int
    var startHour: Int
    var startMinute: Int
    var endHour: Int
    var endMinute: Int
    var location: String
    var kind: ScheduleKind

    init(id: UUID = UUID(), title: String, weekday: Int, startHour: Int, startMinute: Int, endHour: Int, endMinute: Int, location: String, kind: ScheduleKind) {
        self.id = id
        self.title = title
        self.weekday = weekday
        self.startHour = startHour
        self.startMinute = startMinute
        self.endHour = endHour
        self.endMinute = endMinute
        self.location = location
        self.kind = kind
    }

    var timeRangeLabel: String {
        String(format: "%02d:%02d – %02d:%02d", startHour, startMinute, endHour, endMinute)
    }

    var sortValue: Int {
        startHour * 60 + startMinute
    }

    static let samples: [ScheduleBlock] = [
        ScheduleBlock(title: "Algorithmique", weekday: 0, startHour: 8, startMinute: 0, endHour: 10, endMinute: 0, location: "Amphi A", kind: .cours),
        ScheduleBlock(title: "Mathématiques", weekday: 0, startHour: 10, startMinute: 15, endHour: 12, endMinute: 15, location: "Salle 204", kind: .td),
        ScheduleBlock(title: "Atelier projet", weekday: 1, startHour: 14, startMinute: 0, endHour: 17, endMinute: 0, location: "Labo 3", kind: .tp),
        ScheduleBlock(title: "Bases de données", weekday: 2, startHour: 9, startMinute: 0, endHour: 11, endMinute: 0, location: "Salle B12", kind: .cours),
        ScheduleBlock(title: "Anglais", weekday: 3, startHour: 13, startMinute: 30, endHour: 15, endMinute: 30, location: "Salle 108", kind: .td),
        ScheduleBlock(title: "Physique", weekday: 4, startHour: 10, startMinute: 0, endHour: 12, endMinute: 0, location: "Amphi C", kind: .cours),
        ScheduleBlock(title: "Travail personnel", weekday: 6, startHour: 9, startMinute: 0, endHour: 10, endMinute: 30, location: "Bibliothèque", kind: .personnel),
        ScheduleBlock(title: "Révisions", weekday: 6, startHour: 10, startMinute: 30, endHour: 12, endMinute: 0, location: "Bibliothèque", kind: .personnel),
        ScheduleBlock(title: "Projet personnel", weekday: 6, startHour: 14, startMinute: 0, endHour: 16, endMinute: 0, location: "Maison", kind: .personnel),
        ScheduleBlock(title: "Sport", weekday: 6, startHour: 17, startMinute: 0, endHour: 18, endMinute: 0, location: "Gymnase", kind: .personnel)
    ]
}

struct HomeworkItem: Identifiable, Hashable, Codable {
    let id: UUID
    var title: String
    var subject: String
    var dueWeekday: Int
    var dueLabel: String

    init(id: UUID = UUID(), title: String, subject: String, dueWeekday: Int, dueLabel: String) {
        self.id = id
        self.title = title
        self.subject = subject
        self.dueWeekday = dueWeekday
        self.dueLabel = dueLabel
    }

    static let samples: [HomeworkItem] = [
        HomeworkItem(title: "Exercices chapitre 4", subject: "Mathématiques", dueWeekday: 3, dueLabel: "Jeudi · 18:00"),
        HomeworkItem(title: "Rapport de TP", subject: "Algorithmique", dueWeekday: 4, dueLabel: "Vendredi · 18:00"),
        HomeworkItem(title: "Lecture guidée", subject: "Anglais", dueWeekday: 0, dueLabel: "Lundi · 09:00"),
        HomeworkItem(title: "Révisions du contrôle", subject: "Physique", dueWeekday: 1, dueLabel: "Mardi · 20:00")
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

    static func weekdayIndex(for date: Date) -> Int {
        (Calendar.current.component(.weekday, from: date) + 5) % 7
    }

    static func fullDateLabel(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "EEEE d MMMM yyyy"
        let label = formatter.string(from: date)
        return label.prefix(1).uppercased() + label.dropFirst()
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

    static var initialSubTab: Int {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-sub"), index + 1 < args.count {
            switch args[index + 1] {
            case "1", "taches", "tasks":
                return 1
            default:
                return 0
            }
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

    static var showScheduleInitial: Bool {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-schedule"), index + 1 < args.count {
            return args[index + 1] == "1"
        }
        return false
    }

    static var showProfileInitial: Bool {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-profile"), index + 1 < args.count {
            return args[index + 1] == "1"
        }
        return false
    }

    static var typingInitial: Bool {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-typing"), index + 1 < args.count {
            return args[index + 1] == "1"
        }
        return false
    }

    static var topInitial: Bool {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-top"), index + 1 < args.count {
            return args[index + 1] == "1"
        }
        return false
    }

    /// Mode démo utilisé uniquement par les captures CI (`-demo 1`).
    /// Sur l'iPhone, l'app démarre sans données fictives (tout vient du VPS).
    static var demoMode: Bool {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-demo"), index + 1 < args.count {
            return args[index + 1] == "1"
        }
        return false
    }

    static var forcedTheme: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-theme"), index + 1 < args.count else { return nil }
        switch args[index + 1] {
        case "sombre", "dark", "1":
            return "sombre"
        case "clair", "light", "0":
            return "clair"
        default:
            return nil
        }
    }

    static var themeInitial: String {
        forcedTheme ?? "clair"
    }
}
