import SwiftUI
import SwiftData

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
                    ContentUnavailableView(
                        "Nothing completed yet.",
                        systemImage: "checkmark.circle"
                    )
                } else {
                    List {
                        ForEach(completedItems) { item in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .strikethrough()
                                if let completedAt = item.completedAt {
                                    Text(completedAt, style: .relative)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    modelContext.delete(item)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Completed")
        }
    }
}
