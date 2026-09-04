import SwiftUI
import SwiftData
import WidgetKit

struct CompletedView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [TodoItem]

    private var completedItems: [TodoItem] {
        allItems
            .filter { $0.isCompleted }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if completedItems.isEmpty {
                    EmptyTasksView(title: "Nothing completed", systemImage: "checkmark.circle", hint: "Finished tasks appear here")
                } else {
                    List {
                        ForEach(completedItems) { item in
                            TaskRowLabel(
                                title: item.title,
                                isCompleted: true,
                                subtitle: item.completedAt.map { relativeDate($0) }
                            )
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    modelContext.delete(item)
                                    try? modelContext.save()
                                    WidgetCenter.shared.reloadAllTimelines()
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .tint(.red)
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button {
                                    withAnimation(.easeOut(duration: 0.25)) { item.uncomplete() }
                                    try? modelContext.save()
                                    WidgetCenter.shared.reloadAllTimelines()
                                } label: {
                                    Label("Undo", systemImage: "arrow.uturn.backward")
                                }
                                .tint(Color.accent)
                            }
                        }
                    }
                    .taskListStyle()
                    .refreshable {
                        await SyncService.sync(context: modelContext)
                    }
                }
            }
            .navigationTitle("Completed")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if !completedItems.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        TaskCountBadge(count: completedItems.count)
                    }
                }
            }
        }
    }

    private func relativeDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
