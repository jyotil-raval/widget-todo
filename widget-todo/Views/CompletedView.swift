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
                    ContentUnavailableView(
                        "Nothing completed yet.",
                        systemImage: "checkmark.circle"
                    )
                } else {
                    List {
                        Section {
                            ForEach(completedItems) { item in
                                SpineRow(color: .brass) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.title)
                                            .strikethrough()
                                            .foregroundStyle(Color.ink.opacity(0.7))
                                        if let completedAt = item.completedAt {
                                            Text(completedAt, style: .relative)
                                                .font(.ledgerMono(11))
                                                .foregroundStyle(Color.ink.opacity(0.45))
                                        }
                                    }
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
                                        withAnimation(.easeOut(duration: 0.25)) { item.uncomplete() }
                                        try? modelContext.save()
                                        WidgetCenter.shared.reloadAllTimelines()
                                    } label: {
                                        Label("Undo", systemImage: "arrow.uturn.backward")
                                    }
                                    .tint(Color.brass)
                                }
                            }
                        } header: {
                            LedgerEyebrow(title: "Completed", count: completedItems.count, tint: .brass)
                                .textCase(nil)
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(Color.ledger)
                }
            }
            .navigationTitle("Completed")
        }
    }
}
