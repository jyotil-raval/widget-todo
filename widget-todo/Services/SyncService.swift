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
    private static let lastSyncedUserIDKey = "SyncService.lastSyncedUserID"
    private static let pendingDeleteIDsKey = "SyncService.pendingDeleteIDs"

    private static var pendingDeleteIDs: Set<UUID> {
        get {
            let raw = UserDefaults.standard.stringArray(forKey: pendingDeleteIDsKey) ?? []
            return Set(raw.compactMap(UUID.init))
        }
        set {
            UserDefaults.standard.set(newValue.map(\.uuidString), forKey: pendingDeleteIDsKey)
        }
    }

    private static func markPendingDelete(_ id: UUID) {
        var ids = pendingDeleteIDs
        ids.insert(id)
        pendingDeleteIDs = ids
    }

    private static func clearPendingDelete(_ id: UUID) {
        var ids = pendingDeleteIDs
        ids.remove(id)
        pendingDeleteIDs = ids
    }

    /// Retries Supabase deletes that were tombstoned locally but never confirmed remotely
    /// (e.g. offline at delete time). Runs before push/pull so a still-pending id can be
    /// excluded from the merge below even if this retry also fails.
    private static func retryPendingDeletes() async {
        let ids = pendingDeleteIDs
        guard !ids.isEmpty else { return }
        for id in ids {
            do {
                try await SupabaseManager.shared.client
                    .from(table)
                    .delete()
                    .eq("id", value: id)
                    .execute()
                clearPendingDelete(id)
            } catch {
                print("SyncService: pending delete retry error: \(error)")
            }
        }
    }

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
        defer { print("SyncService: sync complete") }

        do {
            // The local SwiftData store is a single shared file with no per-user scoping.
            // If the signed-in identity changed since the last sync (different account, or a
            // stale store left over from a previous session), the old rows don't belong to the
            // current user — purge them before pushing anything, or they'd leak into the new
            // account's remote data (and stay visible locally/in the widget either way).
            let userId = try await SupabaseManager.shared.client.auth.session.user.id
            print("SyncService: sync started, user=\(userId)")
            if UserDefaults.standard.string(forKey: lastSyncedUserIDKey) != userId.uuidString {
                purgeLocalStore(context: context)
                UserDefaults.standard.set(userId.uuidString, forKey: lastSyncedUserIDKey)
            }
        } catch {
            return
        }

        guard let localItems = try? context.fetch(FetchDescriptor<TodoItem>()) else { return }

        // Verify the client actually has an active session immediately before pushing —
        // PostgREST requests without one fall back to the anon role and get rejected by
        // row-level security instead of failing loudly, so check explicitly rather than
        // let that surface as a confusing "permission denied".
        guard (try? await SupabaseManager.shared.client.auth.session) != nil else {
            return
        }

        await retryPendingDeletes()

        do {
            // Push first so brand-new local items exist remotely before the merge below.
            print("SyncService: pushing \(localItems.count) items")
            try await push(items: localItems)
            let remoteItems = try await pull()
            let tombstoned = pendingDeleteIDs

            var localByID = Dictionary(uniqueKeysWithValues: localItems.map { ($0.id, $0) })
            var didChange = false

            for remote in remoteItems {
                guard !tombstoned.contains(remote.id) else { continue }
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
            print("SyncService: push error: \(error)")
            return
        }
    }

    /// Deletes a task both locally and on Supabase. The item is removed locally
    /// immediately; if the Supabase delete fails (e.g. offline), the id is tombstoned
    /// via `markPendingDelete` so `sync()` retries it and `pull()`'s merge won't
    /// reinsert the row in the meantime.
    static func deleteTask(_ item: TodoItem, context: ModelContext) async {
        let id = item.id
        context.delete(item)
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()

        markPendingDelete(id)
        do {
            try await SupabaseManager.shared.client
                .from(table)
                .delete()
                .eq("id", value: id)
                .execute()
            clearPendingDelete(id)
        } catch {
            print("SyncService: delete error: \(error)")
        }
    }

    /// Deletes every local task and refreshes the widget. Called when the signed-in identity
    /// changes (see `sync`) and from `AuthService.signOut` so the previous account's tasks
    /// don't linger on screen — or in the widget — after sign-out.
    static func purgeLocalStore(context: ModelContext) {
        guard let items = try? context.fetch(FetchDescriptor<TodoItem>()) else { return }
        guard !items.isEmpty else { return }
        for item in items { context.delete(item) }
        try? context.save()
        UserDefaults.standard.removeObject(forKey: pendingDeleteIDsKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Clears the remembered signed-in identity so the next `sync` re-evaluates ownership
    /// from scratch rather than trusting stale state left over from before a sign-out.
    static func forgetSyncedIdentity() {
        UserDefaults.standard.removeObject(forKey: lastSyncedUserIDKey)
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
