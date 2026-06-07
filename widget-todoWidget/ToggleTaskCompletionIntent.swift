import AppIntents
import SwiftData
import WidgetKit

struct ToggleTaskCompletionIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Task Completion"

    @Parameter(title: "Task ID")
    var taskID: String

    init() {}

    init(taskID: String) {
        self.taskID = taskID
    }

    func perform() async throws -> some IntentResult {
        let context = await SharedDataStore.shared.container.mainContext

        guard let targetUUID = UUID(uuidString: taskID) else {
            return .result()
        }

        let allItems = (try? context.fetch(FetchDescriptor<TodoItem>())) ?? []
        guard let item = allItems.first(where: { $0.id == targetUUID }) else {
            return .result()
        }

        item.isCompleted = true
        item.completedAt = Date()
        item.category = .completed
        item.assignedToTomorrowOn = nil  // invariant: leaving any category clears this

        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()

        return .result()
    }
}
