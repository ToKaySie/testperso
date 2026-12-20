import SwiftUI

struct PlanningView: View {
    @State private var events: [PlanEvent] = PlanEvent.samples
    @State private var scheduleBlocks: [ScheduleBlock] = ScheduleBlock.samples
    @State private var selectedDay: Int = OrbCalendar.todayIndex
    @State private var mode: PlanningMode = LaunchOptions.initialPlanMode
    @State private var showSchedule: Bool = LaunchOptions.showScheduleInitial
    @State private var showAddSheet = false
    @State private var showAddScheduleSheet = false

    private var today: Int { OrbCalendar.todayIndex }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 16) {
                    segmentedControl
                    scheduleToggle

                    if mode == .week {
                        if showSchedule {
                            scheduleWeekSection
                            homeworkSection
                        }
                        weekStrip
                        weekList
                        upcomingSection
                    } else {
                        dayNavigation
                        dayContent
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .background(Color.orbBackground.ignoresSafeArea())
        .sheet(isPresented: $showAddSheet) {
            AddEventSheet(weekday: selectedDay) { event in
                events.append(event)
            }
        }
        .sheet(isPresented: $showAddScheduleSheet) {
            AddScheduleSheet(weekday: selectedDay) { block in
                scheduleBlocks.append(block)
            }
        }
    }

    // MARK: - En-tête

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Planification")
                    .font(.system(size: 34, weight: .bold))
                Text(mode == .week ? "Semaine du \(OrbCalendar.dayNumber(for: 0)) au \(OrbCalendar.dayNumber(for: 6))" : "Vue quotidienne")
                    .font(.subheadline)
                    .foregroundStyle(Color.orbSecondaryText)
            }
            Spacer()
            OrbHeaderButton(systemName: "plus") { showAddSheet = true }
                .accessibilityLabel("Ajouter un événement")
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    private var segmentedControl: some View {
        HStack(spacing: 2) {
            segmentButton(title: "Semaine", value: .week)
            segmentButton(title: "Jour", value: .day)
        }
        .padding(3)
        .background(Color.orbSurfaceElevated, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.orbSeparator, lineWidth: 0.5))
        .padding(.horizontal, 18)
    }

    private func segmentButton(title: String, value: PlanningMode) -> some View {
        let isSelected = mode == value
        return Button {
            withAnimation(.snappy(duration: 0.18)) {
                mode = value
            }
        } label: {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .foregroundStyle(isSelected ? Color.orbBubbleUserText : Color.orbText)
                .background(isSelected ? Color.orbBubbleUser : Color.clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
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
        }
        .buttonStyle(.glass)
        .padding(.horizontal, 18)
        .accessibilityLabel("Afficher l'emploi du temps")
    }

    // MARK: - Vue Semaine

    private var weekStrip: some View {
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { day in
                Button {
                    selectedDay = day
                } label: {
                    VStack(spacing: 5) {
                        Text(OrbCalendar.dayNames[day])
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Color.orbSecondaryText)
                        Text(OrbCalendar.dayNumber(for: day))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .frame(width: 36, height: 36)
                            .foregroundStyle(day == selectedDay ? Color.orbBubbleUserText : Color.orbText)
                            .background(day == selectedDay ? Color.orbBubbleUser : Color.clear, in: Circle())
                            .overlay(
                                Circle()
                                    .strokeBorder(day == today && day != selectedDay ? Color.orbBubbleUser.opacity(0.35) : Color.clear, lineWidth: 1)
                            )
                        Circle()
                            .fill(hasEvents(day) ? Color.orbBubbleUser.opacity(day == selectedDay ? 0.8 : 0.35) : Color.clear)
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
        .padding(.horizontal, 18)
    }

    // MARK: - Emploi du temps (optionnel, généraliste)

    private var scheduleWeekSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Emploi du temps")
                    .font(.title3.bold())
                Spacer()
                Button("Ajouter") { showAddScheduleSheet = true }
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.glass)
                    .controlSize(.small)
            }
            .padding(.horizontal, 22)

            VStack(spacing: 0) {
                ForEach(daysWithSchedule, id: \.self) { day in
                    scheduleDayRow(day)
                    if day != daysWithSchedule.last {
                        Divider().overlay(Color.orbSeparator).padding(.leading, 58)
                    }
                }
                if daysWithSchedule.isEmpty {
                    Text("Aucun cours enregistré — ajoute ton premier créneau avec « Ajouter ».")
                        .font(.subheadline)
                        .foregroundStyle(Color.orbSecondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                }
            }
            .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
            .padding(.horizontal, 18)
        }
    }

    private func scheduleDayRow(_ day: Int) -> some View {
        let blocks = scheduleBlocks(for: day)
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(OrbCalendar.dayNames[day])
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(day == today ? Color.orbText : Color.orbSecondaryText)
                Text(OrbCalendar.dayNumber(for: day))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
            }
            .frame(width: 34, alignment: .leading)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(blocks) { block in
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(block.timeRangeLabel)
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                            Text(block.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                        }
                        Text("\(block.kind.rawValue) · \(block.location)")
                            .font(.caption)
                            .foregroundStyle(Color.orbSecondaryText)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.orbSurfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contextMenu {
                        Button(role: .destructive) {
                            withAnimation(.snappy) {
                                scheduleBlocks.removeAll { $0.id == block.id }
                            }
                        } label: {
                            Label("Supprimer", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    private var homeworkSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Devoirs & travaux")
                .font(.title3.bold())
                .padding(.horizontal, 22)
            VStack(spacing: 0) {
                ForEach(Array(HomeworkItem.samples.enumerated()), id: \.element.id) { index, item in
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
                    if index < HomeworkItem.samples.count - 1 {
                        Divider().overlay(Color.orbSeparator).padding(.leading, 62)
                    }
                }
            }
            .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
            .padding(.horizontal, 18)
        }
    }

    private var daysWithSchedule: [Int] {
        (0..<7).filter { !scheduleBlocks(for: $0).isEmpty }
    }

    private func scheduleBlocks(for day: Int) -> [ScheduleBlock] {
        scheduleBlocks.filter { $0.weekday == day }.sorted { $0.sortValue < $1.sortValue }
    }

    // MARK: - Liste semaine / À venir

    private var weekList: some View {
        VStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { day in
                weekRow(day)
                if day < 6 {
                    Divider().overlay(Color.orbSeparator).padding(.leading, 58)
                }
            }
        }
        .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
        .padding(.horizontal, 18)
    }

    private func weekRow(_ day: Int) -> some View {
        let dayEvents = nonDailyEvents(for: day)
        return Button {
            selectedDay = day
            mode = .day
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(OrbCalendar.dayNames[day])
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(day == today ? Color.orbText : Color.orbSecondaryText)
                    Text(OrbCalendar.dayNumber(for: day))
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                }
                .frame(width: 34, alignment: .leading)

                if dayEvents.isEmpty {
                    Text("Libre")
                        .font(.footnote)
                        .foregroundStyle(Color.orbSecondaryText.opacity(0.7))
                    Spacer()
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(dayEvents) { event in
                                HStack(spacing: 5) {
                                    Text(event.timeLabel)
                                        .font(.caption2.weight(.bold))
                                        .monospacedDigit()
                                    Text(event.title)
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(Color.orbText)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Color.orbSurfaceElevated, in: Capsule())
                            }
                        }
                    }
                }

                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.orbSecondaryText.opacity(0.6))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("À venir")
                .font(.title3.bold())
                .padding(.horizontal, 22)
            VStack(spacing: 0) {
                ForEach(Array(upcomingEvents.enumerated()), id: \.element.id) { index, event in
                    HStack(spacing: 12) {
                        Image(systemName: event.symbol)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.orbText)
                            .frame(width: 36, height: 36)
                            .background(Color.orbSurfaceElevated, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title)
                                .font(.subheadline.weight(.semibold))
                            Text("\(OrbCalendar.upcomingLabel(weekday: event.weekday)) · \(event.timeLabel)")
                                .font(.caption)
                                .foregroundStyle(Color.orbSecondaryText)
                        }
                        Spacer()
                        Text(event.timeLabel)
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Color.orbSecondaryText)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    if index < upcomingEvents.count - 1 {
                        Divider().overlay(Color.orbSeparator).padding(.leading, 62)
                    }
                }
            }
            .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
            .padding(.horizontal, 18)
        }
    }

    // MARK: - Vue Jour

    private var dayNavigation: some View {
        HStack {
            OrbHeaderButton(systemName: "chevron.left") {
                selectedDay = (selectedDay + 6) % 7
            }

            Spacer()

            VStack(spacing: 2) {
                Text(OrbCalendar.fullDateLabel(for: selectedDay))
                    .font(.headline)
                if selectedDay == today {
                    Text("Aujourd'hui")
                        .font(.caption)
                        .foregroundStyle(Color.orbSecondaryText)
                }
            }

            Spacer()

            OrbHeaderButton(systemName: "chevron.right") {
                selectedDay = (selectedDay + 1) % 7
            }
        }
        .padding(.horizontal, 24)
    }

    private var dayContent: some View {
        VStack(spacing: 16) {
            daySection(title: "Routine quotidienne", events: dailyEvents, emptyText: "Aucune routine quotidienne")
            if showSchedule {
                scheduleDaySection
                homeworkSection
            }
            daySection(title: "Événements du jour", events: nonDailyEvents(for: selectedDay), emptyText: "Aucun événement prévu — profite !")
        }
    }

    private var scheduleDaySection: some View {
        let blocks = scheduleBlocks(for: selectedDay)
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
                        .contextMenu {
                            Button(role: .destructive) {
                                withAnimation(.snappy) {
                                    scheduleBlocks.removeAll { $0.id == block.id }
                                }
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
                        .contextMenu {
                            Button(role: .destructive) {
                                delete(event)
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

    private var dailyEvents: [PlanEvent] {
        events.filter { $0.repeatDaily }.sorted { $0.sortValue < $1.sortValue }
    }

    private var upcomingEvents: [PlanEvent] {
        let sorted = events.filter { !$0.repeatDaily }.sorted { lhs, rhs in
            let left = (lhs.weekday - today + 7) % 7
            let right = (rhs.weekday - today + 7) % 7
            if left != right { return left < right }
            return lhs.sortValue < rhs.sortValue
        }
        return Array(sorted.prefix(5))
    }

    private func nonDailyEvents(for day: Int) -> [PlanEvent] {
        events.filter { !$0.repeatDaily && $0.weekday == day }.sorted { $0.sortValue < $1.sortValue }
    }

    private func hasEvents(_ day: Int) -> Bool {
        events.contains { $0.repeatDaily || $0.weekday == day }
    }

    private func delete(_ event: PlanEvent) {
        withAnimation(.snappy) {
            events.removeAll { $0.id == event.id }
        }
    }
}

struct AddEventSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (PlanEvent) -> Void

    @State private var title = ""
    @State private var weekday: Int
    @State private var time: Date = {
        var components = DateComponents()
        components.hour = 9
        components.minute = 0
        return Calendar.current.date(from: components) ?? Date()
    }()
    @State private var repeatDaily = false

    init(weekday: Int, onSave: @escaping (PlanEvent) -> Void) {
        self.onSave = onSave
        _weekday = State(initialValue: weekday)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Événement") {
                    TextField("Titre", text: $title)
                    DatePicker("Heure", selection: $time, displayedComponents: .hourAndMinute)
                    if !repeatDaily {
                        Picker("Jour", selection: $weekday) {
                            ForEach(0..<7, id: \.self) { day in
                                Text(OrbCalendar.dayFullNames[day]).tag(day)
                            }
                        }
                    }
                    Toggle("Chaque jour", isOn: $repeatDaily)
                }
            }
            .navigationTitle("Nouvel événement")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") {
                        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
                        let event = PlanEvent(
                            title: trimmed.isEmpty ? "Événement" : trimmed,
                            weekday: weekday,
                            hour: components.hour ?? 9,
                            minute: components.minute ?? 0,
                            symbol: "calendar",
                            repeatDaily: repeatDaily
                        )
                        onSave(event)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct AddScheduleSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (ScheduleBlock) -> Void

    @State private var title = ""
    @State private var kind: ScheduleKind = .cours
    @State private var weekday: Int
    @State private var location = ""
    @State private var startTime: Date = {
        var components = DateComponents()
        components.hour = 8
        components.minute = 0
        return Calendar.current.date(from: components) ?? Date()
    }()
    @State private var endTime: Date = {
        var components = DateComponents()
        components.hour = 10
        components.minute = 0
        return Calendar.current.date(from: components) ?? Date()
    }()

    init(weekday: Int, onSave: @escaping (ScheduleBlock) -> Void) {
        self.onSave = onSave
        _weekday = State(initialValue: weekday)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Séance") {
                    TextField("Matière / titre", text: $title)
                    Picker("Type", selection: $kind) {
                        ForEach(ScheduleKind.allCases, id: \.self) { kind in
                            Text(kind.rawValue).tag(kind)
                        }
                    }
                    Picker("Jour", selection: $weekday) {
                        ForEach(0..<7, id: \.self) { day in
                            Text(OrbCalendar.dayFullNames[day]).tag(day)
                        }
                    }
                }
                Section("Horaire et lieu") {
                    DatePicker("Début", selection: $startTime, displayedComponents: .hourAndMinute)
                    DatePicker("Fin", selection: $endTime, displayedComponents: .hourAndMinute)
                    TextField("Salle / lieu (optionnel)", text: $location)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle("Nouveau cours")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") {
                        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        let start = Calendar.current.dateComponents([.hour, .minute], from: startTime)
                        let end = Calendar.current.dateComponents([.hour, .minute], from: endTime)
                        let block = ScheduleBlock(
                            title: trimmed.isEmpty ? "Cours" : trimmed,
                            weekday: weekday,
                            startHour: start.hour ?? 8,
                            startMinute: start.minute ?? 0,
                            endHour: end.hour ?? 10,
                            endMinute: end.minute ?? 0,
                            location: location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "À définir" : location,
                            kind: kind
                        )
                        onSave(block)
                        dismiss()
                    }
                }
            }
        }
    }
}
