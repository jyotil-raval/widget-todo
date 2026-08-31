import SwiftUI
import SwiftData
import WidgetKit

struct TomorrowView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [TodoItem]
    @State private var newTaskTitle = ""
    @State private var recentlyCompleted: [GhostRow] = []
    @State private var actionItem: TodoItem?

    private var tomorrowItems: [TodoItem] {
        allItems
            .filter { $0.category == .tomorrow }
            .sorted { $0.createdAt < $1.createdAt }
    }

    private var visibleGhosts: [GhostRow] {
        let cutoff = Date().addingTimeInterval(-60)
        return recentlyCompleted.filter { $0.completedAt > cutoff }
    }

    var body: some View {
        NavigationStack {
            Group {
                if tomorrowItems.isEmpty && visibleGhosts.isEmpty {
                    EmptyTasksView(title: "No tasks", systemImage: "calendar")
                } else {
                    List {
                        ForEach(tomorrowItems) { item in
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
            .navigationTitle("Tomorrow")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if !tomorrowItems.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        TaskCountBadge(count: tomorrowItems.count)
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
                Button("Move to Today") {
                    if let item = actionItem { withAnimation(.easeOut(duration: 0.25)) { moveToToday(item) } }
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
            modelContext.insert(TodoItem(title: title, category: .tomorrow))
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

    private func moveToToday(_ item: TodoItem) {
        item.category = .today
        item.assignedToTomorrowOn = nil
        item.updatedAt = Date()
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
        Task {
            await SyncService.sync(context: modelContext)
        }
    }
}
