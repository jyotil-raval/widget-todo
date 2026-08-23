import SwiftData
import Foundation

enum TaskCategory: String, Codable, CaseIterable {
    case today
    case tomorrow
    case someday
    case completed
}

enum TodoSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [TodoItem.self] }

    @Model
    final class TodoItem {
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
}

enum TodoSchemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [TodoItem.self] }

    @Model
    final class TodoItem {
        var id: UUID
        var title: String
        var notes: String
        var category: TaskCategory
        var isCompleted: Bool
        var createdAt: Date
        var completedAt: Date?
        var assignedToTomorrowOn: Date?
        /// The bucket this task was in before it was completed, so `uncomplete()` can restore it.
        var previousCategory: TaskCategory?

        init(title: String, notes: String = "", category: TaskCategory) {
            self.id = UUID()
            self.title = title
            self.notes = notes
            self.category = category
            self.isCompleted = false
            self.createdAt = Date()
            self.completedAt = nil
            self.assignedToTomorrowOn = (category == .tomorrow) ? Calendar.current.startOfDay(for: Date()) : nil
            self.previousCategory = nil
        }

        /// Marks the task done, remembering its bucket so `uncomplete()` can restore it.
        func complete() {
            previousCategory = category
            category = .completed
            isCompleted = true
            completedAt = Date()
            assignedToTomorrowOn = nil
        }

        /// Reverses `complete()`, restoring the task to the bucket it was completed from.
        func uncomplete() {
            let restored = previousCategory ?? .today
            category = restored
            isCompleted = false
            completedAt = nil
            previousCategory = nil
            assignedToTomorrowOn = (restored == .tomorrow) ? Calendar.current.startOfDay(for: Date()) : nil
        }
    }
}

enum TodoSchemaV3: VersionedSchema {
    static var versionIdentifier = Schema.Version(3, 0, 0)
    static var models: [any PersistentModel.Type] { [TodoItem.self] }

    @Model
    final class TodoItem {
        var id: UUID
        var title: String
        var notes: String
        var category: TaskCategory
        var isCompleted: Bool
        var createdAt: Date
        var completedAt: Date?
        var assignedToTomorrowOn: Date?
        /// The bucket this task was in before it was completed, so `uncomplete()` can restore it.
        var previousCategory: TaskCategory?
        /// Bumped on every category change, completion, or title edit — drives Supabase last-write-wins sync merges.
        /// Declared with an inline default so SwiftData's lightweight migration can backfill existing V2 rows.
        var updatedAt: Date = Date()

        init(title: String, notes: String = "", category: TaskCategory) {
            self.id = UUID()
            self.title = title
            self.notes = notes
            self.category = category
            self.isCompleted = false
            self.createdAt = Date()
            self.completedAt = nil
            self.assignedToTomorrowOn = (category == .tomorrow) ? Calendar.current.startOfDay(for: Date()) : nil
            self.previousCategory = nil
            self.updatedAt = Date()
        }

        /// Marks the task done, remembering its bucket so `uncomplete()` can restore it.
        func complete() {
            previousCategory = category
            category = .completed
            isCompleted = true
            completedAt = Date()
            assignedToTomorrowOn = nil
            updatedAt = Date()
        }

        /// Reverses `complete()`, restoring the task to the bucket it was completed from.
        func uncomplete() {
            let restored = previousCategory ?? .today
            category = restored
            isCompleted = false
            completedAt = nil
            previousCategory = nil
            assignedToTomorrowOn = (restored == .tomorrow) ? Calendar.current.startOfDay(for: Date()) : nil
            updatedAt = Date()
        }
    }
}

enum TodoMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [TodoSchemaV1.self, TodoSchemaV2.self, TodoSchemaV3.self] }

    static var stages: [MigrationStage] {
        [
            MigrationStage.lightweight(fromVersion: TodoSchemaV1.self, toVersion: TodoSchemaV2.self),
            MigrationStage.lightweight(fromVersion: TodoSchemaV2.self, toVersion: TodoSchemaV3.self)
        ]
    }
}

/// The model type used throughout the app — always the latest schema version.
typealias TodoItem = TodoSchemaV3.TodoItem
