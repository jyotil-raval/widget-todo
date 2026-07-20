import SwiftData
import Foundation

final class SharedDataStore {
    static let shared = SharedDataStore()

    let container: ModelContainer

    private init() {
        let schema = Schema(versionedSchema: TodoSchemaV2.self)

        guard let appGroupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: "group.com.jyotil.widgettodo"
        ) else {
            fatalError("App Group container not available — verify entitlements for both targets")
        }

        let storeURL = appGroupURL.appendingPathComponent("widget-todo.sqlite")

        // ─────────────────────────────────────────────────────────────────────
        // PHASE 2 — CloudKit sync configuration goes here.
        //
        // Replace the ModelConfiguration below with:
        //   ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .automatic)
        //
        // Additionally:
        //   1. Add the CloudKit capability to both targets in Xcode.
        //   2. Add NSUbiquitousContainers to entitlements.
        //   3. Choose a CloudKit container identifier (e.g. iCloud.com.jyotil.widgettodo).
        //   4. Ensure all @Model properties remain Codable-compatible.
        //
        // Do NOT add any CloudKit code until Phase 2 is ready.
        // ─────────────────────────────────────────────────────────────────────
        let config = ModelConfiguration(schema: schema, url: storeURL)

        do {
            container = try ModelContainer(for: schema, migrationPlan: TodoMigrationPlan.self, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }
}
