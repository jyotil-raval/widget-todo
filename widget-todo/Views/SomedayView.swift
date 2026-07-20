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
                    ContentUnavailableView(
                        "Someday pile is clear.",
                        systemImage: "tray.full"
                    )
                } else {
                    List(selection: $selection) {
                        Section {
                            ForEach(somedayItems) { item in
                                SpineRow(color: item.category.spineColor) {
                                    Text(item.title)
                                        .foregroundStyle(Color.ink)
                                }
                                .listRowBackground(Color.ledger)
                                .tag(item.id)
                                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                    Button {
                                        promotingItem = item
                                    } label: {
                                        Label("Move", systemImage: "arrow.up.circle")
                                    }
                                    .tint(Color.brass)
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        modelContext.delete(item)
                                        try? modelContext.save()
                                        WidgetCenter.shared.reloadAllTimelines()
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                        } header: {
                            LedgerEyebrow(title: "Someday", count: somedayItems.count, tint: .moss)
                                .textCase(nil)
                        }
                    }
                    .environment(\.editMode, $editMode)
                    .scrollContentBackground(.hidden)
                    .background(Color.ledger)
                }
            }
            .navigationTitle("Someday")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(editMode.isEditing ? "Done" : "Edit") {
                        withAnimation {
                            if editMode.isEditing {
                                editMode = .inactive
                                selection.removeAll()
                            } else {
                                editMode = .active
                            }
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if editMode.isEditing {
                    if !selection.isEmpty {
                        multiSelectToolbar
                    }
                } else {
                    inputBar
                }
            }
            .confirmationDialog(
                "Move Task",
                isPresented: Binding(
                    get: { promotingItem != nil },
                    set: { if !$0 { promotingItem = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Move to Today") {
                    if let item = promotingItem { withAnimation(.easeOut(duration: 0.25)) { promote(item, to: .today) } }
                }
                Button("Move to Tomorrow") {
                    if let item = promotingItem { withAnimation(.easeOut(duration: 0.25)) { promote(item, to: .tomorrow) } }
                }
                Button("Cancel", role: .cancel) {}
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

    private var multiSelectToolbar: some View {
        HStack {
            Button("Move to Today") { promoteSelected(to: .today) }
                .buttonStyle(.borderedProminent)
                .tint(Color.ember)
            Spacer()
            Button("Move to Tomorrow") { promoteSelected(to: .tomorrow) }
                .buttonStyle(.borderedProminent)
                .tint(Color.dusk)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.regularMaterial)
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
    }

    private func promote(_ item: TodoItem, to category: TaskCategory) {
        item.category = category
        // invariant: only .tomorrow carries assignedToTomorrowOn
        item.assignedToTomorrowOn = (category == .tomorrow)
            ? Calendar.current.startOfDay(for: Date())
            : nil
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func promoteSelected(to category: TaskCategory) {
        let today = Calendar.current.startOfDay(for: Date())
        for item in somedayItems where selection.contains(item.id) {
            item.category = category
            item.assignedToTomorrowOn = (category == .tomorrow) ? today : nil
        }
        selection.removeAll()
        withAnimation { editMode = .inactive }
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
