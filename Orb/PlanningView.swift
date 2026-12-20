import SwiftUI

struct PlanningView: View {
    @State private var events: [PlanEvent] = PlanEvent.samples
    @State private var selectedDay: Int = OrbCalendar.todayIndex
    @State private var mode: PlanningMode = LaunchOptions.initialPlanMode
    @State private var showAddSheet = false

    private var today: Int { OrbCalendar.todayIndex }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Vue", selection: $mode) {
                        Text("Semaine").tag(PlanningMode.week)
                        Text("Jour").tag(PlanningMode.day)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 18)

                    if mode == .week {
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
    }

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
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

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
                            .foregroundStyle(day == selectedDay ? Color.orbBackground : Color.primary)
                            .background(day == selectedDay ? Color.primary : Color.clear, in: Circle())
                            .overlay(
                                Circle()
                                    .strokeBorder(day == today && day != selectedDay ? Color.primary.opacity(0.35) : Color.clear, lineWidth: 1)
                            )
                        Circle()
                            .fill(hasEvents(day) ? Color.primary.opacity(day == selectedDay ? 0.8 : 0.35) : Color.clear)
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
                        .foregroundStyle(day == today ? Color.primary : Color.orbSecondaryText)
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
                                .foregroundStyle(.primary)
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
                            .foregroundStyle(.primary)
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

    private var dayNavigation: some View {
        HStack {
            Button {
                selectedDay = (selectedDay + 6) % 7
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .background(Color.orbSurface, in: Circle())
                    .overlay(Circle().strokeBorder(Color.orbSeparator, lineWidth: 0.5))
            }
            .buttonStyle(.plain)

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

            Button {
                selectedDay = (selectedDay + 1) % 7
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .background(Color.orbSurface, in: Circle())
                    .overlay(Circle().strokeBorder(Color.orbSeparator, lineWidth: 0.5))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
    }

    private var dayContent: some View {
        VStack(spacing: 16) {
            daySection(title: "Routine quotidienne", events: dailyEvents, emptyText: "Aucune routine quotidienne")
            daySection(title: "Événements du jour", events: nonDailyEvents(for: selectedDay), emptyText: "Aucun événement prévu — profite !")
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
                                .foregroundStyle(.primary)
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
