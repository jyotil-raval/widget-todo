import Auth
import PostgREST
import SwiftData
import WidgetKit
import Foundation
import Supabase

struct TodoRemoteItem: Codable {
    let id: UUID
    let userId: UUID
    let title: String
    let notes: String
    let category: String
    let isCompleted: Bool
    let createdAt: Date
    let completedAt: Date?
    let assignedToTomorrowOn: Date?
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case title
        case notes
        case category
        case isCompleted = "is_completed"
        case createdAt = "created_at"
        case completedAt = "completed_at"
        case assignedToTomorrowOn = "assigned_to_tomorrow_on"
        case updatedAt = "updated_at"
    }
}

struct SyncService {
    private static let table = "todo_items"

    static func push(items: [TodoItem]) async throws {
        guard !items.isEmpty else { return }
        let userId = try await SupabaseManager.shared.client.auth.session.user.id

        let remoteItems = items.map { item in
            TodoRemoteItem(
                id: item.id,
                userId: userId,
                title: item.title,
                notes: item.notes,
                category: item.category.rawValue,
                isCompleted: item.isCompleted,
                createdAt: item.createdAt,
                completedAt: item.completedAt,
                assignedToTomorrowOn: item.assignedToTomorrowOn,
                updatedAt: item.updatedAt
            )
        }

        try await SupabaseManager.shared.client
            .from(table)
            .upsert(remoteItems)
            .execute()
    }

    static func pull() async throws -> [TodoRemoteItem] {
        let userId = try await SupabaseManager.shared.client.auth.session.user.id

        return try await SupabaseManager.shared.client
            .from(table)
            .select()
            .eq("user_id", value: userId)
            .execute()
            .value
    }

    /// Full sync: push local state, pull remote state, merge by `updatedAt` last-write-wins.
    /// Called opportunistically on app foreground — swallows errors (e.g. offline, signed out)
    /// the same way `MigrationService.migrate` does, since sync failures shouldn't block the UI.
    static func sync(context: ModelContext) async {
        guard let localItems = try? context.fetch(FetchDescriptor<TodoItem>()) else { return }

        do {
            // Push first so brand-new local items exist remotely before the merge below.
            try await push(items: localItems)
            let remoteItems = try await pull()

            var localByID = Dictionary(uniqueKeysWithValues: localItems.map { ($0.id, $0) })
            var didChange = false

            for remote in remoteItems {
                if let local = localByID[remote.id] {
                    if remote.updatedAt > local.updatedAt {
                        apply(remote, to: local)
                        didChange = true
                    }
                } else {
                    let inserted = insertItem(from: remote, in: context)
                    localByID[remote.id] = inserted
                    didChange = true
                }
            }

            guard didChange else { return }
            try context.save()
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            return
        }
    }

    private static func apply(_ remote: TodoRemoteItem, to item: TodoItem) {
        item.title = remote.title
        item.notes = remote.notes
        item.category = TaskCategory(rawValue: remote.category) ?? item.category
        item.isCompleted = remote.isCompleted
        item.createdAt = remote.createdAt
        item.completedAt = remote.completedAt
        item.assignedToTomorrowOn = remote.assignedToTomorrowOn
        item.updatedAt = remote.updatedAt
    }

    private static func insertItem(from remote: TodoRemoteItem, in context: ModelContext) -> TodoItem {
        let category = TaskCategory(rawValue: remote.category) ?? .today
        let item = TodoItem(title: remote.title, notes: remote.notes, category: category)
        item.id = remote.id
        item.isCompleted = remote.isCompleted
        item.createdAt = remote.createdAt
        item.completedAt = remote.completedAt
        item.assignedToTomorrowOn = remote.assignedToTomorrowOn
        item.updatedAt = remote.updatedAt
        context.insert(item)
        return item
    }
}
