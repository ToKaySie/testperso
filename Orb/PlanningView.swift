import SwiftUI

struct PlanningView: View {
    @ObservedObject var store: OrbPlanningStore

    @State private var selectedDay: Int = OrbCalendar.todayIndex
    @State private var subTab: Int = LaunchOptions.initialSubTab
    @State private var showSchedule: Bool = LaunchOptions.showScheduleInitial

    private var today: Int { OrbCalendar.todayIndex }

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
    }

    // MARK: - En-tête et sous-onglets

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Planification")
                    .font(.system(size: 34, weight: .bold))
                Text(subTab == 0 ? "Vue quotidienne" : "Toutes les tâches à venir")
                    .font(.subheadline)
                    .foregroundStyle(Color.orbSecondaryText)
            }
            Spacer()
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

    // MARK: - Emploi du temps du jour (exclusivement quotidien)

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
        let items = store.tasks.filter { $0.dueWeekday == selectedDay }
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
                        .contextMenu {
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
                        .contextMenu {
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
        store.events.filter { $0.repeatDaily || $0.weekday == selectedDay }
            .sorted { $0.sortValue < $1.sortValue }
    }

    private func scheduleBlocks(for day: Int) -> [ScheduleBlock] {
        store.scheduleBlocks.filter { $0.weekday == day }.sorted { $0.sortValue < $1.sortValue }
    }
}
