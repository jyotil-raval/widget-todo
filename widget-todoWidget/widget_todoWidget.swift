import WidgetKit
import SwiftUI
import SwiftData
import AppIntents

// MARK: - Entry

struct TodoWidgetEntry: TimelineEntry {
    let date: Date
    /// Active (non-completed) today tasks, sorted by createdAt.
    let todayTasks: [TaskSnapshot]
    /// Tasks completed within the last 60 seconds (large widget only).
    let recentlyCompletedToday: [TaskSnapshot]
    /// Active tomorrow tasks.
    let tomorrowTasks: [TaskSnapshot]
    /// Active someday tasks.
    let somedayTasks: [TaskSnapshot]
}

struct TaskSnapshot: Identifiable {
    let id: UUID
    let title: String
}

// MARK: - Provider

struct TodoWidgetProvider: @MainActor TimelineProvider {
    func placeholder(in context: Context) -> TodoWidgetEntry {
        TodoWidgetEntry(
            date: Date(),
            todayTasks: [
                TaskSnapshot(id: UUID(), title: "Review pull request"),
                TaskSnapshot(id: UUID(), title: "Call dentist"),
                TaskSnapshot(id: UUID(), title: "Buy groceries"),
            ],
            recentlyCompletedToday: [],
            tomorrowTasks: [TaskSnapshot(id: UUID(), title: "Team standup")],
            somedayTasks: [TaskSnapshot(id: UUID(), title: "Read that book")]
        )
    }

    @MainActor func getSnapshot(in context: Context, completion: @escaping (TodoWidgetEntry) -> Void) {
        completion(buildEntry())
    }

    @MainActor func getTimeline(in context: Context, completion: @escaping (Timeline<TodoWidgetEntry>) -> Void) {
        let container = SharedDataStore.shared.container
        MigrationService.migrate(in: container.mainContext)
        let entry = buildEntry()
        // Refresh every minute so recently-completed strikethrough rows vanish on time.
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 1, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    @MainActor private func buildEntry() -> TodoWidgetEntry {
        let context = SharedDataStore.shared.container.mainContext
        let allItems = (try? context.fetch(FetchDescriptor<TodoItem>())) ?? []
        let now = Date()

        let todayTasks = allItems
            .filter { $0.category == .today && !$0.isCompleted }
            .sorted { $0.createdAt < $1.createdAt }
            .map { TaskSnapshot(id: $0.id, title: $0.title) }

        let recentlyCompleted = allItems
            .filter { item in
                item.isCompleted &&
                item.completedAt != nil &&
                now.timeIntervalSince(item.completedAt!) <= 60
            }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
            .map { TaskSnapshot(id: $0.id, title: $0.title) }

        let tomorrowTasks = allItems
            .filter { $0.category == .tomorrow && !$0.isCompleted }
            .sorted { $0.createdAt < $1.createdAt }
            .map { TaskSnapshot(id: $0.id, title: $0.title) }

        let somedayTasks = allItems
            .filter { $0.category == .someday && !$0.isCompleted }
            .sorted { $0.createdAt < $1.createdAt }
            .map { TaskSnapshot(id: $0.id, title: $0.title) }

        return TodoWidgetEntry(
            date: now,
            todayTasks: todayTasks,
            recentlyCompletedToday: recentlyCompleted,
            tomorrowTasks: tomorrowTasks,
            somedayTasks: somedayTasks
        )
    }
}

// MARK: - Shared row view

private struct TaskRowView: View {
    let title: String
    var strikethrough: Bool = false

    var body: some View {
        Text(title)
            .font(.system(size: 13))
            .lineLimit(1)
            .strikethrough(strikethrough)
            .foregroundStyle(strikethrough ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Small widget view (top 3 today, completed hidden)

private struct SmallWidgetView: View {
    let entry: TodoWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Today")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            if entry.todayTasks.isEmpty {
                Spacer()
                Text("Nothing today")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
            } else {
                ForEach(entry.todayTasks.prefix(3)) { task in
                    TaskRowView(title: task.title)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(URL(string: "widgettodo://today"))
    }
}

// MARK: - Medium widget view (top 5 today, completed hidden, per-row deep link)

private struct MediumWidgetView: View {
    let entry: TodoWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Today")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            if entry.todayTasks.isEmpty {
                Spacer()
                Text("All clear for today")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
            } else {
                ForEach(entry.todayTasks.prefix(5)) { task in
                    Link(destination: URL(string: "widgettodo://today")!) {
                        TaskRowView(title: task.title)
                            .padding(.vertical, 1)
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Large widget view (adaptive 7-row layout, interactive completion)

private struct LargeWidgetView: View {
    let entry: TodoWidgetEntry

    private struct Section {
        let header: String
        let totalCount: Int
        let tasks: [TaskSnapshot]
        let isCompleted: Bool  // true = recentlyCompleted ghost rows
    }

    private var sections: [Section] {
        let allToday = entry.todayTasks + entry.recentlyCompletedToday
        let maxRows = 7

        if allToday.count >= maxRows {
            return [Section(
                header: "Today",
                totalCount: allToday.count,
                tasks: Array(allToday.prefix(maxRows)),
                isCompleted: false
            )]
        }

        var result: [Section] = []
        var remaining = maxRows

        let todaySection = Section(
            header: "Today",
            totalCount: allToday.count,
            tasks: allToday,
            isCompleted: false
        )
        result.append(todaySection)
        remaining -= allToday.count

        if remaining > 0 && !entry.tomorrowTasks.isEmpty {
            let slice = Array(entry.tomorrowTasks.prefix(remaining))
            result.append(Section(
                header: "Tomorrow",
                totalCount: entry.tomorrowTasks.count,
                tasks: slice,
                isCompleted: false
            ))
            remaining -= slice.count
        }

        if remaining > 0 && !entry.somedayTasks.isEmpty {
            let slice = Array(entry.somedayTasks.prefix(remaining))
            result.append(Section(
                header: "Someday",
                totalCount: entry.somedayTasks.count,
                tasks: slice,
                isCompleted: false
            ))
        }

        return result
    }

    private var recentlyCompletedIDs: Set<UUID> {
        Set(entry.recentlyCompletedToday.map { $0.id })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(sections, id: \.header) { section in
                sectionView(section)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func sectionView(_ section: Section) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(section.header)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)

                if section.totalCount > 0 {
                    Text("\(section.totalCount)")
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(.secondary.opacity(0.25))
                        .clipShape(Capsule())
                }
            }

            if section.tasks.isEmpty {
                Text("Nothing here")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                ForEach(section.tasks) { task in
                    let isRecentlyCompleted = recentlyCompletedIDs.contains(task.id)
                    if section.header == "Today" {
                        // Interactive completion for today section
                        Button(
                            intent: ToggleTaskCompletionIntent(taskID: task.id.uuidString)
                        ) {
                            TaskRowView(title: task.title, strikethrough: isRecentlyCompleted)
                                .padding(.vertical, 2)
                        }
                        .buttonStyle(.plain)
                    } else {
                        TaskRowView(title: task.title)
                            .padding(.vertical, 2)
                    }
                }
            }
        }
    }
}

// MARK: - Entry view dispatcher

struct widget_todoWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodoWidgetEntry

    var body: some View {
        switch family {
        case .systemSmall:
            SmallWidgetView(entry: entry)
        case .systemMedium:
            MediumWidgetView(entry: entry)
        case .systemLarge:
            LargeWidgetView(entry: entry)
        default:
            SmallWidgetView(entry: entry)
        }
    }
}

// MARK: - Widget configuration

struct widget_todoWidget: Widget {
    let kind: String = "widget_todoWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TodoWidgetProvider()) { entry in
            widget_todoWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("To-Do")
        .description("See your tasks at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
