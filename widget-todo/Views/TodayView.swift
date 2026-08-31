import SwiftUI
import SwiftData
import WidgetKit

struct TodayView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [TodoItem]
    @State private var newTaskTitle = ""
    @State private var recentlyCompleted: [GhostRow] = []
    @State private var actionItem: TodoItem?

    private var todayItems: [TodoItem] {
        allItems
            .filter { $0.category == .today }
            .sorted { $0.createdAt < $1.createdAt }
    }

    private var visibleGhosts: [GhostRow] {
        let cutoff = Date().addingTimeInterval(-60)
        return recentlyCompleted.filter { $0.completedAt > cutoff }
    }

    var body: some View {
        NavigationStack {
            Group {
                if todayItems.isEmpty && visibleGhosts.isEmpty {
                    EmptyTasksView(title: "No tasks", systemImage: "checklist")
                } else {
                    List {
                        ForEach(todayItems) { item in
                            TaskRowLabel(title: item.title)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        modelContext.delete(item)
                                        try? modelContext.save()
                                        WidgetCenter.shared.reloadAllTimelines()
                                        Task {
                                            await SyncService.sync(context: modelContext)
                                        }
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                    .tint(.red)
                                }
                                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                    Button {
                                        actionItem = item
                                    } label: {
                                        Label("Options", systemImage: "ellipsis.circle")
                                    }
                                    .tint(Color.accent)
                                }
                        }
                        ForEach(visibleGhosts) { ghost in
                            TaskRowLabel(title: ghost.title, isCompleted: true)
                        }
                    }
                    .taskListStyle()
                }
            }
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if !todayItems.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        TaskCountBadge(count: todayItems.count)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                TaskInputBar(text: $newTaskTitle, onSubmit: addTask)
            }
            .confirmationDialog(
                "Move task",
                isPresented: Binding(
                    get: { actionItem != nil },
                    set: { if !$0 { actionItem = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Move to Tomorrow") {
                    if let item = actionItem { withAnimation(.easeOut(duration: 0.25)) { moveToTomorrow(item) } }
                }
                Button("Mark Complete") {
                    if let item = actionItem { withAnimation(.easeOut(duration: 0.25)) { completeItem(item) } }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                let cutoff = Date().addingTimeInterval(-60)
                recentlyCompleted.removeAll { $0.completedAt <= cutoff }
            }
        }
    }

    private func addTask() {
        let title = newTaskTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        withAnimation(.easeOut(duration: 0.25)) {
            modelContext.insert(TodoItem(title: title, category: .today))
        }
        newTaskTitle = ""
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
        Task {
            await SyncService.sync(context: modelContext)
        }
    }

    private func completeItem(_ item: TodoItem) {
        recentlyCompleted.append(GhostRow(id: item.id, title: item.title, completedAt: Date()))
        item.complete()
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
        Task {
            await SyncService.sync(context: modelContext)
        }
    }

    private func moveToTomorrow(_ item: TodoItem) {
        item.category = .tomorrow
        item.assignedToTomorrowOn = Calendar.current.startOfDay(for: Date())
        item.updatedAt = Date()
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
        Task {
            await SyncService.sync(context: modelContext)
        }
    }
}
