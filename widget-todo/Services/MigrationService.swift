import SwiftData
import WidgetKit
import Foundation

struct MigrationService {
    static func migrate(in context: ModelContext) {
        let today = Calendar.current.startOfDay(for: Date())

        guard let allItems = try? context.fetch(FetchDescriptor<TodoItem>()) else { return }

        let tomorrowItems = allItems.filter { $0.category == .tomorrow }
        var didChange = false

        for item in tomorrowItems {
            if let assigned = item.assignedToTomorrowOn, assigned < today {
                item.category = .today
                item.assignedToTomorrowOn = nil
                didChange = true
            }
        }

        guard didChange else { return }
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
