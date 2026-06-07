import SwiftData
import Foundation

enum TaskCategory: String, Codable, CaseIterable {
    case today
    case tomorrow
    case someday
    case completed
}

@Model
class TodoItem {
    var id: UUID
    var title: String
    var notes: String
    var category: TaskCategory
    var isCompleted: Bool
    var createdAt: Date
    var completedAt: Date?
    var assignedToTomorrowOn: Date?

    init(title: String, notes: String = "", category: TaskCategory) {
        self.id = UUID()
        self.title = title
        self.notes = notes
        self.category = category
        self.isCompleted = false
        self.createdAt = Date()
        self.completedAt = nil
        self.assignedToTomorrowOn = (category == .tomorrow) ? Calendar.current.startOfDay(for: Date()) : nil
    }
}
