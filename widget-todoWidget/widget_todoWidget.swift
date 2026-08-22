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
        // A fresh context per refresh avoids reading stale cached objects: the widget
        // extension process can stay warm across reloads, and its container's mainContext
        // won't see writes the app process made to the shared SQLite file otherwise.
        MigrationService.migrate(in: ModelContext(SharedDataStore.shared.container))
        let entry = buildEntry()
        // Refresh every minute so recently-completed strikethrough rows vanish on time.
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 1, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    @MainActor private func buildEntry() -> TodoWidgetEntry {
        let context = ModelContext(SharedDataStore.shared.container)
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

// MARK: - Small widget view (top 3 today, completed hidden)

private struct SmallWidgetView: View {
    let entry: TodoWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetSectionHeader(title: "Today", count: entry.todayTasks.count, tint: .bucketToday)

            if entry.todayTasks.isEmpty {
                Spacer()
                Text("All clear")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
            } else {
                ForEach(entry.todayTasks.prefix(3)) { task in
                    WidgetTaskRow(title: task.title, accent: .bucketToday)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(URL(string: "widgettodo://today"))
    }
}

// MARK: - Medium widget view (top 5 today, completed hidden, per-row interactive completion)

private struct MediumWidgetView: View {
    let entry: TodoWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            WidgetSectionHeader(title: "Today", count: entry.todayTasks.count, tint: .bucketToday)

            if entry.todayTasks.isEmpty {
                Spacer()
                Text("All clear")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
            } else {
                ForEach(entry.todayTasks.prefix(5)) { task in
                    Button(intent: ToggleTaskCompletionIntent(taskID: task.id.uuidString)) {
                        WidgetTaskRow(title: task.title, accent: .bucketToday)
                            .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Large widget view (adaptive row layout, interactive completion)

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
        // Calibrated to the systemLarge widget's actual content height at this row/header
        // size (~14 rows fit). Was previously 7, which left most of the widget empty and,
        // combined with ghost rows counting toward the budget, could crowd out Tomorrow/Someday
        // entirely even when there was plenty of room left on screen.
        let maxRows = 14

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

    private func bucketColor(for header: String) -> Color {
        switch header {
        case "Today": .bucketToday
        case "Tomorrow": .bucketTomorrow
        case "Someday": .bucketSomeday
        default: .bucketCompleted
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(sections, id: \.header) { section in
                sectionView(section)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func sectionView(_ section: Section) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            WidgetSectionHeader(
                title: section.header,
                count: section.totalCount,
                tint: bucketColor(for: section.header)
            )

            if section.tasks.isEmpty {
                Text("Nothing here")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                ForEach(section.tasks) { task in
                    let isRecentlyCompleted = recentlyCompletedIDs.contains(task.id)
                    if section.header == "Today" {
                        Button(
                            intent: ToggleTaskCompletionIntent(taskID: task.id.uuidString)
                        ) {
                            WidgetTaskRow(
                                title: task.title,
                                strikethrough: isRecentlyCompleted,
                                accent: bucketColor(for: section.header)
                            )
                            .padding(.vertical, 2)
                        }
                        .buttonStyle(.plain)
                    } else {
                        WidgetTaskRow(
                            title: task.title,
                            accent: bucketColor(for: section.header)
                        )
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
                .containerBackground(Color.surface, for: .widget)
        }
        .configurationDisplayName("To-Do")
        .description("See your tasks at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
