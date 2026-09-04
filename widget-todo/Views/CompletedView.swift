import SwiftUI
import SwiftData
import WidgetKit

struct CompletedView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [TodoItem]
    @State private var editMode: EditMode = .inactive
    @State private var selection: Set<UUID> = []
    @State private var showBulkDeleteConfirm = false
    @State private var isBulkDeleting = false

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
                    List(selection: $selection) {
                        ForEach(completedItems) { item in
                            TaskRowLabel(
                                title: item.title,
                                isCompleted: true,
                                subtitle: item.completedAt.map { relativeDate($0) }
                            )
                            .tag(item.id)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    Task {
                                        await SyncService.deleteTask(item, context: modelContext)
                                    }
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
                    .environment(\.editMode, $editMode)
                    .taskListStyle()
                    .refreshable {
                        await SyncService.sync(context: modelContext)
                    }
                }
            }
            .navigationTitle("Completed")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if completedItems.count >= 2 && !editMode.isEditing {
                    ToolbarItem(placement: .topBarTrailing) {
                        TaskCountBadge(count: completedItems.count)
                    }
                }
                if completedItems.count >= 2 {
                    ToolbarItem(placement: .topBarTrailing) {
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
            .safeAreaInset(edge: .bottom) {
                if isBulkDeleting || (editMode.isEditing && !selection.isEmpty) {
                    bulkActionBar
                }
            }
            .bulkDeleteConfirmation(isPresented: $showBulkDeleteConfirm, count: selection.count) {
                deleteSelected()
            }
        }
    }

    private var bulkActionBar: some View {
        HStack(spacing: 12) {
            if isBulkDeleting {
                BulkDeleteProgressView()
                Spacer()
            } else {
                Button(role: .destructive) {
                    showBulkDeleteConfirm = true
                } label: {
                    Text("Delete (\(selection.count))")
                }
                .buttonStyle(.bordered)
                .tint(.red)
                Spacer()
                Text("\(selection.count) selected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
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

    private func deleteSelected() {
        let itemsToDelete = completedItems.filter { selection.contains($0.id) }
        selection.removeAll()
        withAnimation { editMode = .inactive }
        isBulkDeleting = true
        Task {
            for item in itemsToDelete {
                await SyncService.deleteTask(item, context: modelContext)
            }
            isBulkDeleting = false
        }
    }

    private func relativeDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
