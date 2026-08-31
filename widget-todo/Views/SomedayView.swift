import SwiftUI
import SwiftData
import WidgetKit

struct SomedayView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [TodoItem]
    @State private var newTaskTitle = ""
    @State private var editMode: EditMode = .inactive
    @State private var selection: Set<UUID> = []
    @State private var promotingItem: TodoItem?

    private var somedayItems: [TodoItem] {
        allItems
            .filter { $0.category == .someday }
            .sorted { $0.createdAt < $1.createdAt }
    }

    var body: some View {
        NavigationStack {
            Group {
                if somedayItems.isEmpty {
                    EmptyTasksView(title: "Nothing here", systemImage: "tray", hint: "Tasks you save for later land here")
                } else {
                    List(selection: $selection) {
                        ForEach(somedayItems) { item in
                            TaskRowLabel(title: item.title)
                                .tag(item.id)
                                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                    Button {
                                        promotingItem = item
                                    } label: {
                                        Label("Move", systemImage: "arrow.up.circle")
                                    }
                                    .tint(Color.accent)
                                }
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
                        }
                    }
                    .environment(\.editMode, $editMode)
                    .taskListStyle()
                }
            }
            .navigationTitle("Someday")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if !somedayItems.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        HStack(spacing: 16) {
                            if !editMode.isEditing {
                                TaskCountBadge(count: somedayItems.count)
                            }
                            Button(selection.isEmpty ? "Select" : "Select (\(selection.count))") {
                                withAnimation {
                                    if editMode.isEditing {
                                        editMode = .inactive
                                        selection.removeAll()
                                    } else {
                                        editMode = .active
                                    }
                                }
                            }
                            .font(.subheadline)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if editMode.isEditing && !selection.isEmpty {
                    multiSelectToolbar
                } else if !editMode.isEditing {
                    TaskInputBar(text: $newTaskTitle, onSubmit: addTask)
                }
            }
            .confirmationDialog(
                "Move task",
                isPresented: Binding(
                    get: { promotingItem != nil },
                    set: { if !$0 { promotingItem = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Today") {
                    if let item = promotingItem { withAnimation(.easeOut(duration: 0.25)) { promote(item, to: .today) } }
                }
                Button("Tomorrow") {
                    if let item = promotingItem { withAnimation(.easeOut(duration: 0.25)) { promote(item, to: .tomorrow) } }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private var multiSelectToolbar: some View {
        HStack(spacing: 12) {
            Button("Today") { promoteSelected(to: .today) }
                .buttonStyle(.bordered)
            Button("Tomorrow") { promoteSelected(to: .tomorrow) }
                .buttonStyle(.bordered)
            Spacer()
            Text("\(selection.count) selected")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Color.surface)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(height: 0.5)
        }
    }

    private func addTask() {
        let title = newTaskTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        withAnimation(.easeOut(duration: 0.25)) {
            modelContext.insert(TodoItem(title: title, category: .someday))
        }
        newTaskTitle = ""
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
        Task {
            await SyncService.sync(context: modelContext)
        }
    }

    private func promote(_ item: TodoItem, to category: TaskCategory) {
        item.category = category
        item.assignedToTomorrowOn = (category == .tomorrow)
            ? Calendar.current.startOfDay(for: Date())
            : nil
        item.updatedAt = Date()
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
        Task {
            await SyncService.sync(context: modelContext)
        }
    }

    private func promoteSelected(to category: TaskCategory) {
        let today = Calendar.current.startOfDay(for: Date())
        for item in somedayItems where selection.contains(item.id) {
            item.category = category
            item.assignedToTomorrowOn = (category == .tomorrow) ? today : nil
            item.updatedAt = Date()
        }
        selection.removeAll()
        withAnimation { editMode = .inactive }
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
        Task {
            await SyncService.sync(context: modelContext)
        }
    }
}
