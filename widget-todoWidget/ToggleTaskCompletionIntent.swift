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
        // A fresh context avoids reading stale cached objects left over from a previous
        // timeline refresh in this same (possibly still-warm) widget extension process.
        let context = await ModelContext(SharedDataStore.shared.container)

        guard let targetUUID = UUID(uuidString: taskID) else {
            return .result()
        }

        let allItems = (try? context.fetch(FetchDescriptor<TodoItem>())) ?? []
        guard let item = allItems.first(where: { $0.id == targetUUID }) else {
            return .result()
        }

        item.complete()

        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()

        return .result()
    }
}
