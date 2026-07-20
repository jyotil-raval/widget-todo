import SwiftUI
import SwiftData
import WidgetKit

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
                        Section {
                            ForEach(tomorrowItems) { item in
                                SpineRow(color: item.category.spineColor) {
                                    Text(item.title)
                                        .foregroundStyle(Color.ink)
                                }
                                .listRowBackground(Color.ledger)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        modelContext.delete(item)
                                        try? modelContext.save()
                                        WidgetCenter.shared.reloadAllTimelines()
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                    Button {
                                        withAnimation(.easeOut(duration: 0.25)) { completeItem(item) }
                                    } label: {
                                        Label("Done", systemImage: "checkmark")
                                    }
                                    .tint(Color.brass)
                                }
                            }
                            ForEach(visibleGhosts) { ghost in
                                SpineRow(color: .brass) {
                                    Text(ghost.title)
                                        .strikethrough()
                                        .foregroundStyle(Color.ink.opacity(0.5))
                                }
                                .listRowBackground(Color.ledger)
                            }
                        } header: {
                            LedgerEyebrow(title: "Tomorrow", count: tomorrowItems.count, tint: .dusk)
                                .textCase(nil)
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(Color.ledger)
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
                    .foregroundStyle(Color.brass)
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
        withAnimation(.easeOut(duration: 0.25)) {
            // TodoItem.init sets assignedToTomorrowOn = startOfDay(today) for .tomorrow
            modelContext.insert(TodoItem(title: title, category: .tomorrow))
        }
        newTaskTitle = ""
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func completeItem(_ item: TodoItem) {
        recentlyCompleted.append(GhostRow(id: item.id, title: item.title, completedAt: Date()))
        item.complete()
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

private struct GhostRow: Identifiable {
    let id: UUID
    let title: String
    let completedAt: Date
}
