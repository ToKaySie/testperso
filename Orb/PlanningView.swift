import SwiftUI
import UIKit

enum PlanningEditorItem: Identifiable {
    case new
    case event(PlanEvent)
    case block(ScheduleBlock)
    case task(HomeworkItem)

    var id: String {
        switch self {
        case .new:
            return "new"
        case .event(let event):
            return "event-\(event.id.uuidString)"
        case .block(let block):
            return "block-\(block.id.uuidString)"
        case .task(let task):
            return "task-\(task.id.uuidString)"
        }
    }
}

struct PlanningView: View {
    @ObservedObject var store: OrbPlanningStore

    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var showDatePicker = false
    @State private var subTab: Int = LaunchOptions.initialSubTab
    @State private var showSchedule: Bool = LaunchOptions.showScheduleInitial
    @State private var editorItem: PlanningEditorItem?
    @State private var showClearPlanningConfirm = false

    private var selectedWeekday: Int { OrbCalendar.weekdayIndex(for: selectedDate) }
    private var isTodaySelected: Bool { Calendar.current.isDateInToday(selectedDate) }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 16) {
                    subTabControl

                    if subTab == 0 {
                        scheduleToggle
                        dayNavigation
                        if showSchedule {
                            scheduleDaySection
                        }
                        daySection(title: "Tâches du jour", events: todayTasks, emptyText: "Aucune tâche prévue — profite !")
                        if showSchedule {
                            homeworkDaySection
                        }
                    } else {
                        TasksView(store: store)
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .background(Color.orbBackground.ignoresSafeArea())
        .sheet(item: $editorItem) { item in
            PlanningItemEditorSheet(item: item, store: store)
        }
        .sheet(isPresented: $showDatePicker) {
            NavigationStack {
                DatePicker("Choisir une date", selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding(.horizontal, 12)
                    .navigationTitle("Aller à une date")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("OK") { showDatePicker = false }
                        }
                    }
            }
            .presentationDetents([.medium, .large])
        }
        .alert("Vider le planning ?", isPresented: $showClearPlanningConfirm) {
            Button("Tout effacer", role: .destructive) { store.clearAll() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Tous les événements, séances et tâches seront supprimés, manuellement et sur le VPS.")
        }
    }

    private var planningMenu: UIMenu {
        UIMenu(children: [
            UIAction(
                title: "Vider le planning",
                image: UIImage(systemName: "trash"),
                attributes: .destructive
            ) { _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    showClearPlanningConfirm = true
                }
            }
        ])
    }

    // MARK: - En-tête et sous-onglets

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Planification")
                    .font(.system(size: 34, weight: .bold))
                HStack(spacing: 6) {
                    Text(subTab == 0 ? "Vue quotidienne" : "Toutes les tâches à venir")
                        .font(.subheadline)
                        .foregroundStyle(Color.orbSecondaryText)
                    if store.isSyncing {
                        ProgressView()
                            .controlSize(.mini)
                    }
                }
                if let status = store.syncStatus, !status.isEmpty {
                    Text(status)
                        .font(.caption2)
                        .foregroundStyle(Color.orbSecondaryText)
                        .lineLimit(1)
                }
            }
            Spacer()
            OrbMenuButton(
                systemName: "ellipsis",
                menu: planningMenu,
                accessibilityTitle: "Options de planification"
            )
            .frame(width: 36, height: 36)
            OrbHeaderButton(systemName: "plus") {
                editorItem = .new
            }
            .accessibilityLabel("Ajouter au planning")
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    private var subTabControl: some View {
        Picker("Vue de planification", selection: $subTab) {
            Text("Aujourd'hui").tag(0)
            Text("Tâches").tag(1)
        }
        .pickerStyle(.segmented)
        .animation(.snappy(duration: 0.2), value: subTab)
        .padding(.horizontal, 18)
    }

    private var scheduleToggle: some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) {
                showSchedule.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: showSchedule ? "checkmark.circle.fill" : "calendar.badge.plus")
                    .font(.system(size: 14, weight: .semibold))
                Text("Emploi du temps")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(showSchedule ? "Activé" : "Optionnel")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.orbSecondaryText)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .contentShape(Capsule())
        }
        .buttonStyle(.glass)
        .padding(.horizontal, 18)
        .accessibilityLabel("Afficher l'emploi du temps")
    }

    // MARK: - Navigation jour

    private var dayNavigation: some View {
        let calendar = Calendar.current
        return HStack {
            OrbHeaderButton(systemName: "chevron.left") {
                withAnimation(.snappy(duration: 0.2)) {
                    selectedDate = calendar.date(byAdding: .day, value: -1, to: selectedDate) ?? selectedDate
                }
            }
            .accessibilityLabel("Jour précédent")

            Spacer()

            VStack(spacing: 2) {
                Button {
                    showDatePicker = true
                } label: {
                    Text(OrbCalendar.fullDateLabel(for: selectedDate))
                        .font(.headline)
                        .foregroundStyle(Color.orbText)
                        .contentTransition(.opacity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Choisir une date")
                if isTodaySelected {
                    Text("Aujourd'hui")
                        .font(.caption)
                        .foregroundStyle(Color.orbSecondaryText)
                } else {
                    Button("Aujourd'hui") {
                        withAnimation(.snappy(duration: 0.2)) {
                            selectedDate = calendar.startOfDay(for: Date())
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(Color.orbSecondaryText)
                    .accessibilityLabel("Revenir à aujourd'hui")
                }
            }
            .animation(.snappy(duration: 0.2), value: selectedDate)

            Spacer()

            OrbHeaderButton(systemName: "chevron.right") {
                withAnimation(.snappy(duration: 0.2)) {
                    selectedDate = calendar.date(byAdding: .day, value: 1, to: selectedDate) ?? selectedDate
                }
            }
            .accessibilityLabel("Jour suivant")
        }
        .padding(.horizontal, 24)
    }

    // MARK: - Emploi du temps du jour (exclusivement quotidien)

    private var scheduleDaySection: some View {
        let blocks = scheduleBlocks(for: selectedWeekday)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Emploi du temps")
                .font(.title3.bold())
                .padding(.horizontal, 22)
            VStack(spacing: 0) {
                if blocks.isEmpty {
                    Text("Aucun cours prévu ce jour")
                        .font(.subheadline)
                        .foregroundStyle(Color.orbSecondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                } else {
                    ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
                        HStack(spacing: 12) {
                            Image(systemName: block.kind.symbol)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color.orbText)
                                .frame(width: 36, height: 36)
                                .background(Color.orbSurfaceElevated, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(block.title)
                                    .font(.subheadline.weight(.semibold))
                                Text("\(block.kind.rawValue) · \(block.location)")
                                    .font(.caption)
                                    .foregroundStyle(Color.orbSecondaryText)
                            }
                            Spacer()
                            Text(block.timeRangeLabel)
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(Color.orbSecondaryText)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                        .contextMenu {
                            Button {
                                editorItem = .block(block)
                            } label: {
                                Label("Modifier", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                store.deleteScheduleBlock(block)
                            } label: {
                                Label("Supprimer", systemImage: "trash")
                            }
                        }
                        if index < blocks.count - 1 {
                            Divider().overlay(Color.orbSeparator).padding(.leading, 62)
                        }
                    }
                }
            }
            .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
            .padding(.horizontal, 18)
        }
    }

    private var homeworkDaySection: some View {
        let items = store.tasks.filter { $0.dueWeekday == selectedWeekday }
        return VStack(alignment: .leading, spacing: 10) {
            Text("Devoirs à rendre")
                .font(.title3.bold())
                .padding(.horizontal, 22)
            VStack(spacing: 0) {
                if items.isEmpty {
                    Text("Aucun devoir à rendre ce jour")
                        .font(.subheadline)
                        .foregroundStyle(Color.orbSecondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                } else {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        HStack(spacing: 12) {
                            Image(systemName: "doc.text.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color.orbText)
                                .frame(width: 36, height: 36)
                                .background(Color.orbSurfaceElevated, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                Text(item.subject)
                                    .font(.caption)
                                    .foregroundStyle(Color.orbSecondaryText)
                            }
                            Spacer()
                            Text(item.dueLabel)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.orbSecondaryText)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                        .contextMenu {
                            Button {
                                editorItem = .task(item)
                            } label: {
                                Label("Modifier", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                store.deleteTask(item)
                            } label: {
                                Label("Supprimer", systemImage: "trash")
                            }
                        }
                        if index < items.count - 1 {
                            Divider().overlay(Color.orbSeparator).padding(.leading, 62)
                        }
                    }
                }
            }
            .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
            .padding(.horizontal, 18)
        }
    }

    private func daySection(title: String, events sectionEvents: [PlanEvent], emptyText: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title3.bold())
                .padding(.horizontal, 22)
            VStack(spacing: 0) {
                if sectionEvents.isEmpty {
                    Text(emptyText)
                        .font(.subheadline)
                        .foregroundStyle(Color.orbSecondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                } else {
                    ForEach(Array(sectionEvents.enumerated()), id: \.element.id) { index, event in
                        HStack(spacing: 12) {
                            Image(systemName: event.symbol)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color.orbText)
                                .frame(width: 36, height: 36)
                                .background(Color.orbSurfaceElevated, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(event.title)
                                    .font(.subheadline.weight(.semibold))
                                Text(event.repeatDaily ? "Tous les jours" : OrbCalendar.dayFullNames[event.weekday])
                                    .font(.caption)
                                    .foregroundStyle(Color.orbSecondaryText)
                            }
                            Spacer()
                            Text(event.timeLabel)
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(Color.orbSecondaryText)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                        .contextMenu {
                            Button {
                                editorItem = .event(event)
                            } label: {
                                Label("Modifier", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                store.deleteEvent(event)
                            } label: {
                                Label("Supprimer", systemImage: "trash")
                            }
                        }
                        if index < sectionEvents.count - 1 {
                            Divider().overlay(Color.orbSeparator).padding(.leading, 62)
                        }
                    }
                }
            }
            .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
            .padding(.horizontal, 18)
        }
    }

    // MARK: - Données

    private var todayTasks: [PlanEvent] {
        store.events.filter { $0.repeatDaily || $0.weekday == selectedWeekday }
            .sorted { $0.sortValue < $1.sortValue }
    }

    private func scheduleBlocks(for day: Int) -> [ScheduleBlock] {
        store.scheduleBlocks.filter { $0.weekday == day }.sorted { $0.sortValue < $1.sortValue }
    }
}

// MARK: - Éditeur d'élément de planning

struct PlanningItemEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: OrbPlanningStore
    let item: PlanningEditorItem

    enum EditionKind: Int, CaseIterable {
        case event = 0
        case block = 1
        case task = 2
    }

    @State private var kind: EditionKind
    @State private var title: String
    @State private var weekday: Int
    @State private var time: Date
    @State private var endTime: Date
    @State private var repeatDaily: Bool
    @State private var location: String
    @State private var scheduleKind: ScheduleKind
    @State private var subject: String
    @State private var dueLabel: String

    private let existingID: UUID?
    private let existingSymbol: String

    init(item: PlanningEditorItem, store: OrbPlanningStore) {
        self.item = item
        self.store = store
        let calendar = Calendar.current
        func date(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
        }

        switch item {
        case .new:
            _kind = State(initialValue: .event)
            _title = State(initialValue: "")
            _weekday = State(initialValue: OrbCalendar.todayIndex)
            _time = State(initialValue: date(9, 0))
            _endTime = State(initialValue: date(10, 0))
            _repeatDaily = State(initialValue: false)
            _location = State(initialValue: "")
            _scheduleKind = State(initialValue: .cours)
            _subject = State(initialValue: "")
            _dueLabel = State(initialValue: "")
            existingID = nil
            existingSymbol = "calendar"
        case .event(let event):
            _kind = State(initialValue: .event)
            _title = State(initialValue: event.title)
            _weekday = State(initialValue: event.weekday)
            _time = State(initialValue: date(event.hour, event.minute))
            _endTime = State(initialValue: date(min(event.hour + 1, 23), event.minute))
            _repeatDaily = State(initialValue: event.repeatDaily)
            _location = State(initialValue: "")
            _scheduleKind = State(initialValue: .cours)
            _subject = State(initialValue: "")
            _dueLabel = State(initialValue: "")
            existingID = event.id
            existingSymbol = event.symbol
        case .block(let block):
            _kind = State(initialValue: .block)
            _title = State(initialValue: block.title)
            _weekday = State(initialValue: block.weekday)
            _time = State(initialValue: date(block.startHour, block.startMinute))
            _endTime = State(initialValue: date(block.endHour, block.endMinute))
            _repeatDaily = State(initialValue: false)
            _location = State(initialValue: block.location)
            _scheduleKind = State(initialValue: block.kind)
            _subject = State(initialValue: "")
            _dueLabel = State(initialValue: "")
            existingID = block.id
            existingSymbol = "calendar"
        case .task(let task):
            _kind = State(initialValue: .task)
            _title = State(initialValue: task.title)
            _weekday = State(initialValue: task.dueWeekday)
            _time = State(initialValue: date(9, 0))
            _endTime = State(initialValue: date(10, 0))
            _repeatDaily = State(initialValue: false)
            _location = State(initialValue: "")
            _scheduleKind = State(initialValue: .cours)
            _subject = State(initialValue: task.subject)
            _dueLabel = State(initialValue: task.dueLabel)
            existingID = task.id
            existingSymbol = "calendar"
        }
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func components(_ date: Date) -> (hour: Int, minute: Int) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0, c.minute ?? 0)
    }

    private var blockTimeValid: Bool {
        let start = components(time)
        let end = components(endTime)
        return end.hour * 60 + end.minute > start.hour * 60 + start.minute
    }

    private var canSave: Bool {
        guard !trimmedTitle.isEmpty else { return false }
        if kind == .block && !blockTimeValid { return false }
        return true
    }

    var body: some View {
        NavigationStack {
            Form {
                if existingID == nil {
                    Section {
                        Picker("Type", selection: $kind) {
                            Text("Événement").tag(EditionKind.event)
                            Text("Séance").tag(EditionKind.block)
                            Text("Devoir").tag(EditionKind.task)
                        }
                        .pickerStyle(.segmented)
                    }
                }

                if kind == .event {
                    Section("Événement") {
                        TextField("Titre", text: $title)
                        Picker("Jour", selection: $weekday) {
                            ForEach(0..<7, id: \.self) { day in
                                Text(OrbCalendar.dayFullNames[day]).tag(day)
                            }
                        }
                        DatePicker("Heure", selection: $time, displayedComponents: .hourAndMinute)
                        Toggle("Tous les jours", isOn: $repeatDaily)
                    }
                } else if kind == .block {
                    Section("Séance d'emploi du temps") {
                        TextField("Matière / titre", text: $title)
                        Picker("Jour", selection: $weekday) {
                            ForEach(0..<7, id: \.self) { day in
                                Text(OrbCalendar.dayFullNames[day]).tag(day)
                            }
                        }
                        DatePicker("Début", selection: $time, displayedComponents: .hourAndMinute)
                        DatePicker("Fin", selection: $endTime, displayedComponents: .hourAndMinute)
                        if !blockTimeValid {
                            Text("L'heure de fin doit être après le début.")
                                .font(.caption)
                                .foregroundStyle(Color.orbSecondaryText)
                        }
                        TextField("Lieu", text: $location)
                        Picker("Type de séance", selection: $scheduleKind) {
                            ForEach(ScheduleKind.allCases, id: \.self) { value in
                                Text(value.rawValue).tag(value)
                            }
                        }
                    }
                } else {
                    Section("Devoir") {
                        TextField("Intitulé", text: $title)
                        TextField("Matière", text: $subject)
                        Picker("Jour de rendu", selection: $weekday) {
                            ForEach(0..<7, id: \.self) { day in
                                Text(OrbCalendar.dayFullNames[day]).tag(day)
                            }
                        }
                        TextField("Échéance (ex. Jeudi · 18:00)", text: $dueLabel)
                    }
                }
            }
            .navigationTitle(existingID == nil ? "Ajouter" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save() }
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let start = components(time)
        switch kind {
        case .event:
            let event = PlanEvent(
                id: existingID ?? UUID(),
                title: trimmedTitle,
                weekday: weekday,
                hour: start.hour,
                minute: start.minute,
                symbol: existingSymbol,
                repeatDaily: repeatDaily
            )
            if existingID == nil {
                store.addEvent(event)
            } else {
                store.updateEvent(event)
            }
        case .block:
            let end = components(endTime)
            let block = ScheduleBlock(
                id: existingID ?? UUID(),
                title: trimmedTitle,
                weekday: weekday,
                startHour: start.hour,
                startMinute: start.minute,
                endHour: end.hour,
                endMinute: end.minute,
                location: location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "À définir" : location.trimmingCharacters(in: .whitespacesAndNewlines),
                kind: scheduleKind
            )
            if existingID == nil {
                store.addScheduleBlock(block)
            } else {
                store.updateScheduleBlock(block)
            }
        case .task:
            let trimmedSubject = subject.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedDue = dueLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            let task = HomeworkItem(
                id: existingID ?? UUID(),
                title: trimmedTitle,
                subject: trimmedSubject.isEmpty ? "Général" : trimmedSubject,
                dueWeekday: weekday,
                dueLabel: trimmedDue.isEmpty ? "À venir" : trimmedDue
            )
            if existingID == nil {
                store.addTask(task)
            } else {
                store.updateTask(task)
            }
        }
        dismiss()
    }
}
