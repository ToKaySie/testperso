import SwiftUI

struct TasksView: View {
    let events: [PlanEvent]
    let scheduleBlocks: [ScheduleBlock]

    private var today: Int { OrbCalendar.todayIndex }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("À venir")
                        .font(.title3.bold())
                        .padding(.horizontal, 22)
                    taskCard
                }
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .background(Color.orbBackground.ignoresSafeArea())
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Tâches")
                    .font(.system(size: 34, weight: .bold))
                Text("Toutes les tâches à venir")
                    .font(.subheadline)
                    .foregroundStyle(Color.orbSecondaryText)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    private var taskCard: some View {
        VStack(spacing: 0) {
            if allTasks.isEmpty {
                Text("Aucune tâche à venir")
                    .font(.subheadline)
                    .foregroundStyle(Color.orbSecondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            } else {
                ForEach(Array(allTasks.enumerated()), id: \.element.id) { index, task in
                    HStack(spacing: 12) {
                        Image(systemName: task.symbol)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.orbText)
                            .frame(width: 36, height: 36)
                            .background(Color.orbSurfaceElevated, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(task.title)
                                .font(.subheadline.weight(.semibold))
                            Text(task.subtitle)
                                .font(.caption)
                                .foregroundStyle(Color.orbSecondaryText)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(task.timeLabel)
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Color.orbSecondaryText)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    if index < allTasks.count - 1 {
                        Divider().overlay(Color.orbSeparator).padding(.leading, 62)
                    }
                }
            }
        }
        .background(Color.orbSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orbSeparator, lineWidth: 0.5))
        .padding(.horizontal, 18)
    }

    private struct UnifiedTask: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let timeLabel: String
        let symbol: String
        let sortKey: Int
    }

    private var allTasks: [UnifiedTask] {
        var tasks: [UnifiedTask] = []

        for event in events {
            let offset = event.repeatDaily ? 0 : (event.weekday - today + 7) % 7
            let dayLabel = event.repeatDaily ? "Aujourd'hui · tous les jours" : OrbCalendar.upcomingLabel(weekday: event.weekday)
            tasks.append(UnifiedTask(
                id: "event-\(event.id.uuidString)",
                title: event.title,
                subtitle: "\(dayLabel) · \(event.timeLabel)",
                timeLabel: event.timeLabel,
                symbol: event.symbol,
                sortKey: offset * 1440 + event.hour * 60 + event.minute
            ))
        }

        for block in scheduleBlocks {
            let offset = (block.weekday - today + 7) % 7
            let minutes = block.startHour * 60 + block.startMinute
            tasks.append(UnifiedTask(
                id: "block-\(block.id.uuidString)",
                title: block.title,
                subtitle: "\(OrbCalendar.upcomingLabel(weekday: block.weekday)) · \(block.timeRangeLabel) · \(block.location)",
                timeLabel: block.timeRangeLabel,
                symbol: block.kind.symbol,
                sortKey: offset * 1440 + minutes
            ))
        }

        for item in HomeworkItem.samples {
            let offset = (item.dueWeekday - today + 7) % 7
            tasks.append(UnifiedTask(
                id: "homework-\(item.title)-\(item.dueWeekday)",
                title: item.title,
                subtitle: "\(item.subject) · à rendre \(item.dueLabel)",
                timeLabel: item.dueLabel,
                symbol: "doc.text.fill",
                sortKey: offset * 1440 + 18 * 60
            ))
        }

        return tasks.sorted { lhs, rhs in
            if lhs.sortKey != rhs.sortKey { return lhs.sortKey < rhs.sortKey }
            return lhs.title < rhs.title
        }
    }
}
