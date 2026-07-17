# Coding Conventions

**Analysis Date:** 2026-07-17

## Naming Patterns

**Files:**
- PascalCase for single-responsibility components: `TodoItem.swift`, `TodayView.swift`, `MigrationService.swift`
- Multi-word files use camelCase with leading lowercase: `widget_todoApp.swift`, `widget_todoWidget.swift`, `widget_todoWidgetBundle.swift`
- View files grouped by domain: Views in `widget-todo/Views/`, Models in `widget-todo/Models/`, Services in `widget-todo/Services/`

**Functions:**
- camelCase for all functions: `completeItem()`, `buildEntry()`, `addTask()`, `migrate()`
- Private helper functions use `private func` keyword: `private func addTask()`, `private func promote()`
- Static utility functions in structs: `MigrationService.migrate(in:)`

**Variables:**
- camelCase for all variables and properties: `modelContext`, `newTaskTitle`, `visibleGhosts`, `tomorrowItems`, `recentlyCompleted`, `selectedTab`
- Private properties use `private var`: `private var modelContext`, `private var recentlyCompleted`
- Computed properties use `private var` with getter logic: `private var todayItems: [TodoItem] { ... }`

**Types:**
- PascalCase for all types: `TodoItem`, `TodayView`, `TaskCategory`, `MigrationService`, `SharedDataStore`, `TodoWidgetProvider`, `GhostRow`
- Enum values use lowercase: `.today`, `.tomorrow`, `.someday`, `.completed`
- Protocol conformance listed after type name or on following line if multiple

**Constants:**
- Static properties for configuration: `static let shared`, `static var title`
- Enum raw values: lowercase strings (`.today`, `.tomorrow`)

## Code Style

**Formatting:**
- No external formatter configured (relies on Xcode defaults)
- 4-space indentation (Swift standard)
- Struct-based for Views and stateless services
- Class-based only for shared mutable state (`SharedDataStore`)
- Modifier chains for SwiftUI views with proper line breaks for readability

**Linting:**
- Not detected — no `.eslintrc`, `.swiftformat`, or `swiftlint.yml` configured

**Indentation:**
```swift
// Function definition
private func completeItem(_ item: TodoItem) {
    recentlyCompleted.append(GhostRow(id: item.id, title: item.title, completedAt: Date()))
    item.isCompleted = true
    item.completedAt = Date()
    item.category = .completed
}
```

## Import Organization

**Order (strictly observed):**
1. Framework imports (SwiftUI, SwiftData, Foundation, WidgetKit, AppIntents)
2. Imports grouped by framework with no blank lines between related imports

**Examples:**
```swift
// App side
import SwiftUI
import SwiftData

// Service side
import SwiftData
import WidgetKit
import Foundation

// Widget side
import WidgetKit
import SwiftUI
import SwiftData
import AppIntents
```

**Path Aliases:**
- None detected — full module paths always used

## Error Handling

**Patterns:**
- **Guard-let with try?:** `guard let allItems = try? context.fetch(FetchDescriptor<TodoItem>()) else { return }`
  - Location: `widget-todo/Services/MigrationService.swift:9`
- **Silent error catching:** Errors wrapped with `try?` are silently ignored; no error logging performed
  - Used for data fetches that may fail: `let allItems = (try? context.fetch(...)) ?? []`
  - Location: `widget-todoWidget/widget_todoWidget.swift:57`
- **Guard-else-fatalError for critical paths:** Used only for initialization failures that cannot recover
  - Location: `widget-todo/Shared/SharedDataStore.swift:12-15` (App Group container failure)
  - Location: `widget-todo/Shared/SharedDataStore.swift:38-40` (ModelContainer creation failure)
- **Do-catch for initialization:** Used when constructing critical objects that must succeed
  ```swift
  do {
      container = try ModelContainer(for: schema, configurations: [config])
  } catch {
      fatalError("Could not create ModelContainer: \(error)")
  }
  ```
  - Location: `widget-todo/Shared/SharedDataStore.swift:36-40`

**No error reporting:** Errors are not logged or propagated to UI; they are either silently ignored or cause immediate termination.

## Logging

**Framework:** No dedicated logging framework used

**Patterns:**
- Comments used to explain behavior instead of runtime logging
- Line comments explain invariants and important state transitions
  - Location: `widget-todo/Views/TodayView.swift:99` — invariant explanation
  - Location: `widget-todo/Views/TomorrowView.swift:90-91` — initialization behavior documentation
  - Location: `widget-todoWidget/ToggleTaskCompletionIntent.swift:32` — invariant preservation comment
- Block comments for multi-line guidance
  - Location: `widget-todo/Shared/SharedDataStore.swift:20-33` — CloudKit Phase 2 setup instructions

## Comments

**When to Comment:**
- Comments explain architectural invariants, especially the `assignedToTomorrowOn` field behavior
- Comments document future phases (e.g., CloudKit sync in `SharedDataStore`)
- Comments clarify non-obvious state transitions (completing items, migration)
- Comments explain why/when loops exist (e.g., the 60-second ghost row timer)

**JSDoc/TSDoc:**
- Documentation comments use `///` for significant properties
- Location: `widget-todoWidget/widget_todoWidget.swift:10-17` (TodoWidgetEntry properties)
- Not used for every property — reserved for non-obvious fields

**Example:**
```swift
/// Active (non-completed) today tasks, sorted by createdAt.
let todayTasks: [TaskSnapshot]
/// Tasks completed within the last 60 seconds (large widget only).
let recentlyCompletedToday: [TaskSnapshot]
```

**MARK comments:**
- Used in large multi-component files for section organization
- Format: `// MARK: - [Section Name]` with dash and space
- Location: `widget-todoWidget/widget_todoWidget.swift` (8 MARK sections throughout file)
- Not used in app-side code (Views, Models, Services) — only in multi-section widget file

## Function Design

**Size:** 
- Functions range from 5–20 lines for single responsibilities
- Larger view bodies use `@ViewBuilder` for multi-step composition
- Private helper functions extracted when logic exceeds 10 lines

**Parameters:**
- Use parameter labels for clarity: `func migrate(in context: ModelContext)`
- Omit first parameter label when verb is primary: `func perform() async throws`
- Default parameters used sparingly: `TodoItem(title: String, notes: String = "", category: TaskCategory)`

**Return Values:**
- Computed properties for derived views: `private var todayItems: [TodoItem]`
- Return early pattern with guard: `guard !title.isEmpty else { return }`
- Async functions return `some IntentResult` (Widget intents)
- No explicit nil returns; use guard else to exit

**Async/Concurrency:**
- `.task` modifier for background work in views: `widget-todo/Views/TodayView.swift:62-68`
- `async throws` for Widget intents: `widget-todoWidget/ToggleTaskCompletionIntent.swift:17`
- `Task.isCancelled` check in polling loops: `widget-todo/Views/TodayView.swift:63`

## Module Design

**Exports:**
- Structs for Views and stateless services: `struct TodayView: View`, `struct MigrationService`
- Classes for shared mutable state: `final class SharedDataStore`
- No explicit `public`/`internal` keywords — all types are accessible within app group targets

**Barrel Files:**
- Not used — direct imports of specific types

**Singletons:**
- Singleton pattern: `static let shared = SharedDataStore()` + `private init()`
- Used for `SharedDataStore` (shared data access) only
- Location: `widget-todo/Shared/SharedDataStore.swift:4-5, 9`

**Private Structs for Internal Models:**
- Used for data that belongs to a single view: `private struct GhostRow: Identifiable`
- Location: `widget-todo/Views/TodayView.swift:103-107`, `widget-todo/Views/TomorrowView.swift:104-108`
- Also used for widget-internal data: `private struct TaskRowView: View`, `private struct Section`
- Location: `widget-todoWidget/widget_todoWidget.swift:96-108`, `175-183`

**Property Wrappers:**
- `@main` for app/widget entry points
- `@Environment` for accessing SwiftUI environments
- `@Query` for SwiftData model fetching
- `@State` for view-local state
- `@Parameter` for Widget intent parameters
- `@ViewBuilder` for view composition functions

## SwiftUI-Specific Patterns

**View Composition:**
- Inline view hierarchies in `body` property
- Extract private computed properties for reusable views: `private var inputBar: some View`
- Use `.Group` for conditional branches with multiple views
- Chain modifiers with proper line breaks

**Navigation:**
- `NavigationStack` for app navigation
- `MainTabView.onOpenURL` for deep linking
- Switch-based routing: `switch url.host { case "today": ... }`

**State Management:**
- `@Query` for reactive data fetching from SwiftData
- `@State` for local UI state (text input, selection, edit mode)
- `@Environment` for injected dependencies (modelContext)

---

*Convention analysis: 2026-07-17*
