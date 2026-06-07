import SwiftUI
import SwiftData

struct TomorrowView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [TodoItem]
    @State private var newTaskTitle = ""
    @State private var recentlyCompleted: [GhostRow] = []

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
                    ContentUnavailableView(
                        "Nothing for tomorrow yet.",
                        systemImage: "calendar.badge.clock"
                    )
                } else {
                    List {
                        ForEach(tomorrowItems) { item in
                            Text(item.title)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        modelContext.delete(item)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                    Button {
                                        completeItem(item)
                                    } label: {
                                        Label("Done", systemImage: "checkmark")
                                    }
                                    .tint(.green)
                                }
                        }
                        ForEach(visibleGhosts) { ghost in
                            Text(ghost.title)
                                .strikethrough()
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Tomorrow")
            .safeAreaInset(edge: .bottom) {
                inputBar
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

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("Add task…", text: $newTaskTitle)
                .textFieldStyle(.roundedBorder)
                .onSubmit { addTask() }
            Button(action: addTask) {
                Image(systemName: "return")
                    .foregroundStyle(.blue)
            }
            .disabled(newTaskTitle.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.regularMaterial)
    }

    private func addTask() {
        let title = newTaskTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        // TodoItem.init sets assignedToTomorrowOn = startOfDay(today) for .tomorrow
        modelContext.insert(TodoItem(title: title, category: .tomorrow))
        newTaskTitle = ""
    }

    private func completeItem(_ item: TodoItem) {
        recentlyCompleted.append(GhostRow(id: item.id, title: item.title, completedAt: Date()))
        item.isCompleted = true
        item.completedAt = Date()
        item.category = .completed
        item.assignedToTomorrowOn = nil  // invariant: leaving .tomorrow clears this
    }
}

private struct GhostRow: Identifiable {
    let id: UUID
    let title: String
    let completedAt: Date
}
