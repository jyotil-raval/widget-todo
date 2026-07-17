# Codebase Concerns

**Analysis Date:** 2026-07-17

## Dead Code

**Stale widget-todoExtension scaffold directory:**
- Files: `widget-todoExtension/widget_todoExtension.swift`, `widget-todoExtension/widget_todoExtensionBundle.swift`, `widget-todoExtension/Info.plist`
- What's wrong: Template "😀" emoji widget scaffold from Xcode template. **Not a build target** — confirmed via `xcodebuild -list` which only shows `widget-todo` and `widget-todoWidgetExtension` as active targets. This directory can be safely deleted but currently wastes project space.
- Fix approach: Delete the `widget-todoExtension/` directory entirely. The active widget extension source lives in `widget-todoWidget/`.

**Template SwiftData model and view:**
- Files: `widget-todo/Item.swift` (template model), `widget-todo/ContentView.swift` (template view)
- What's wrong: Superseded by `TodoItem` model in `widget-todo/Models/TodoItem.swift` and `MainTabView` in `widget-todo/widget_todoApp.swift`. These files are never instantiated but consume project clutter.
- Fix approach: Delete both files. They were Xcode scaffolding from initial project creation.

## Code Duplication

**60-second strikethrough/ghost row logic duplicated across app and widget:**
- Files: `widget-todo/Views/TodayView.swift` (lines 94-100), `widget-todoWidget/ToggleTaskCompletionIntent.swift` (lines 29-32)
- What's duplicated:
  - `TodayView.completeItem()` sets `isCompleted = true`, `completedAt = Date()`, `category = .completed`, then appends to `recentlyCompleted` array for the 60-second strikethrough effect
  - `ToggleTaskCompletionIntent.perform()` sets the same three properties but has no local strikethrough rendering (it happens server-side on the widget timeline refresh)
  - The app-side polling loop (`TodayView.task`, lines 62-68) manually evicts expired ghosts every 2 seconds
  - The widget side uses `recentlyCompleted` timestamps and a 1-minute timeline refresh (line 51 in `widget_todoWidget.swift`)
- Risk: If completion behavior changes, both sites must be updated. High risk of divergence if only one is modified.
- Fix approach: Extract completion logic into a shared function or service in `widget-todo/Services/` that both entry points call. Alternatively, if the 60-second effect is widget-specific, remove the local `recentlyCompleted` array from `TodayView` entirely and rely on the `isCompleted` flag + filtering; the widget will handle its own ghost rows via timeline snapshots.

**TodayView and TomorrowView nearly identical:**
- Files: `widget-todo/Views/TodayView.swift`, `widget-todo/Views/TomorrowView.swift`
- What's duplicated: Both views have the same structure: category filter, input bar, task list, swipe actions, 60-second polling loop, and `GhostRow` handling. The only differences are the category `.today` vs `.tomorrow`, navigation title, and the comment on line 90 of TomorrowView vs implicit handling in TodayView.
- Risk: Bug fixes or UI changes must be made twice.
- Fix approach: Extract a generic `TaskListView` component parametrized by category, or consolidate into a single tabbed view with a state variable for category.

## Error Handling & Silent Failures

**Widespread try? pattern with no error logging:**
- Files:
  - `widget-todo/Services/MigrationService.swift` (lines 9, 23): fetch and save operations silently fail
  - `widget-todoWidget/ToggleTaskCompletionIntent.swift` (lines 24, 34): fetch and save silently fail
  - `widget-todoWidget/widget_todoWidget.swift` (line 57): fetch silently returns empty array
- What's wrong: If the database becomes corrupted, if App Group container becomes unavailable, or if a save fails, users will see no indication. Tasks will appear to move or complete but won't persist, or migration won't happen.
- Risk: Silent data loss or inconsistency without user awareness.
- Fix approach: Log errors using `os.log` or similar. In the widget intent, consider returning a `.result(dialog: "Failed to complete task")` on error. In the app views, show a warning toast if save fails.

**ModelContainer creation and App Group container access call fatalError:**
- Files: `widget-todo/Shared/SharedDataStore.swift` (lines 15, 39)
- What's wrong: If entitlements are misconfigured or the App Group container is unavailable at runtime, the app crashes immediately with no graceful degradation.
- Risk: App becomes completely unusable instead of providing diagnostic feedback.
- Fix approach: Create a fallback (e.g., in-memory container for testing), or throw a recoverable error that displays an alert with troubleshooting steps.

## Resource Management & Memory Leaks

**Infinite polling loops in TodayView and TomorrowView:**
- Files: `widget-todo/Views/TodayView.swift` (lines 62-68), `widget-todo/Views/TomorrowView.swift` (lines 62-68)
- What's happening:
  ```swift
  .task {
      while !Task.isCancelled {
          try? await Task.sleep(for: .seconds(2))
          let cutoff = Date().addingTimeInterval(-60)
          recentlyCompleted.removeAll { $0.completedAt <= cutoff }
      }
  }
  ```
- Risk:
  - Each view instantiation spawns a new task that runs indefinitely until the view is destroyed
  - If a user navigates back and forth repeatedly, multiple polling loops could accumulate briefly before being cleaned up
  - The `try?` silently swallows any sleep errors
  - The 2-second interval is independent of SwiftUI's view lifecycle; if the view is paused (e.g., backgrounded), the loop continues burning CPU
- Fix approach: Use a `Timer` or `DispatchSourceTimer` that's explicitly paused on view disappear, or use `.onReceive(Timer.publish(...))` which respects SwiftUI lifecycle. Consider a single app-wide timer for ghost row cleanup rather than per-view timers.

## Architectural Fragility

**Manual enforcement of assignedToTomorrowOn invariant:**
- Files: `widget-todo/Models/TodoItem.swift` (line 30), and multiple write sites:
  - `widget-todo/Views/TodayView.swift` (line 99 — comment only, invariant already nil)
  - `widget-todo/Views/TomorrowView.swift` (line 100)
  - `widget-todo/Views/SomedayView.swift` (lines 133-135, 142)
  - `widget-todoWidget/ToggleTaskCompletionIntent.swift` (line 32)
  - `widget-todo/Services/MigrationService.swift` (line 17)
- Invariant: `assignedToTomorrowOn` must equal `startOfDay(today)` when `category == .tomorrow`, and `nil` otherwise.
- Risk:
  - Invariant is documented only in CLAUDE.md comments and enforced by hand
  - No `didSet`, computed property, or validation to catch violations
  - Adding a new write site (e.g., bulk move, new completion flow) is easy to get wrong
  - If violated, migration will fail silently (CLAUDE.md says "nothing else will catch a violation")
  - Unit tests cannot easily verify the invariant across all code paths (no test target exists)
- Fix approach:
  1. Add a `didSet` observer to `TodoItem.category` that auto-updates `assignedToTomorrowOn` (beware: SwiftData's `@Model` may not support complex didSet logic; test carefully)
  2. Add a computed property `isValidAssignment: Bool` that checks the invariant, and call it in a SwiftUI preview or automated test suite once tests are added
  3. Consolidate category-change logic into a single method `item.move(to: .tomorrow)` in an extension on `TodoItem` that handles the invariant atomically

**Dual migration entry points:**
- Files: `widget-todo/widget_todoApp.swift` (line 15), `widget-todoWidget/widget_todoWidget.swift` (line 48)
- What's happening: Migration runs from two independent trigger points:
  1. App: when `scenePhase` becomes `.active` (entered foreground)
  2. Widget: in `TimelineProvider.getTimeline` (widget refreshes on a 1-minute schedule or when tapped)
- Risk:
  - If the app is backgrounded while the widget refreshes, both could try to mutate the same database simultaneously
  - SwiftData has global write serialization, but concurrent reads + writes can lead to stale data
  - No explicit synchronization (mutex, flag, timestamp) to prevent redundant migrations or detect conflicts
- Fix approach:
  1. Add a `lastMigrationDate: Date?` field to a singleton app preferences store
  2. Both sites check if `lastMigrationDate` is >= today's start-of-day; only run if false
  3. Atomically update `lastMigrationDate` under a lock after migration completes
  4. (Post-CloudKit) Add a server-side source-of-truth migration log

## Testing Gaps

**No test suite or test configuration:**
- Issue: Per CLAUDE.md, there is no `-scheme test` target and no test suite.
- Impact: 
  - Migration logic (`assignedToTomorrowOn` invariant) has no automated verification
  - Widget timeline provider logic (sections calculation, ghost row filtering) is untested
  - Deep linking behavior is untested
  - Completion logic duplication across app and widget has no parity test
  - Regression risk is high when refactoring
- Fix approach: Add a test target:
  ```swift
  xcodebuild test -scheme widget-todo
  ```
  Start with unit tests for `MigrationService.migrate()` and `TodoItem` invariant checks.

**Widget functionality only testable on physical device or simulator:**
- Issue: Per CLAUDE.md, widget interactivity (`ToggleTaskCompletionIntent`) and previews require physical device or Xcode widget simulator, not iOS Simulator.
- Impact: Developers must use specialized hardware/tools to validate widget behavior; CI/CD cannot easily automate widget tests.
- Fix approach: Ensure CI pipeline includes a widget-specific test target if available in future Xcode versions, or document manual testing checklist.

## Performance & Scalability

**Queries fetch all items, then filter client-side:**
- Files: `widget-todo/Views/TodayView.swift` (line 10), `widget-todo/Views/TomorrowView.swift` (line 10), `widget-todo/Views/SomedayView.swift` (line 12), `widget-todoWidget/widget_todoWidget.swift` (lines 57-82)
- What's happening: Every view uses `@Query private var allItems: [TodoItem]` with no predicate, then filters locally:
  ```swift
  private var todayItems: [TodoItem] {
      allItems.filter { $0.category == .today }...
  }
  ```
- Risk:
  - If the task list grows to thousands, every view refresh fetches and filters the entire collection in memory
  - No indexes on `category` field to optimize the query
  - SwiftData's fetch will serialize the entire store to memory
- Scaling threshold: App performance will visibly degrade with >5000 tasks (conservative estimate for SwiftData on-device).
- Fix approach:
  1. Use `FetchDescriptor` predicates to filter at the database level:
     ```swift
     var descriptor = FetchDescriptor<TodoItem>(
         predicate: #Predicate { $0.category == .today }
     )
     ```
  2. Add a unique index on `(category, createdAt)` in SwiftData (if schema supports it).

**Widget timeline refreshes every minute for 60-second ghost rows:**
- Files: `widget-todoWidget/widget_todoWidget.swift` (line 51)
- Issue: The widget timeline is refreshed every 60 seconds (`policy: .after(nextRefresh)`) solely to expire the strikethrough rows. On a home screen with multiple active widgets, this causes frequent CPU wakeups and battery drain.
- Fix approach: 
  1. Implement `relevances()` to signal when the widget is actually relevant (if a task was completed in the last 60 seconds)
  2. Use a longer default refresh interval (e.g., 15 minutes) and only shorten to 1 minute when `recentlyCompletedToday.isEmpty == false`

## Missing CloudKit Phase 2

**CloudKit sync not yet implemented:**
- Files: `widget-todo/Shared/SharedDataStore.swift` (lines 20-33)
- Issue: Stubs with detailed comments indicating CloudKit integration is planned but not started. Schema migration will be required when CloudKit is added.
- Current state: Local-only App Group sync; no multi-device support.
- Fix approach (future phase): Follow the comments in `SharedDataStore.swift` — add `cloudKitDatabase: .automatic` to `ModelConfiguration`, enable CloudKit capability, and ensure `TodoItem` remains `Codable`-compatible.

## Potential Data Consistency Issues

**Missing context.save() after category mutations:**
- Files: Several swipe-to-delete operations and category moves do not explicitly call `context.save()`. SwiftData auto-saves, but relying on implicit behavior can lead to data loss if the app crashes between mutation and auto-save.
- Risk: If the app is force-quit after a category change but before auto-save completes, the change is lost.
- Fix approach: Explicitly call `try? context.save()` after any category mutation, or wrap mutations in an async function that waits for auto-save.

**Deep linking does not validate or support task-specific URLs:**
- Files: `widget-todo/widget_todoApp.swift` (lines 48-56)
- Issue: The URL scheme handler only switches tabs by category; it doesn't support deep links to specific tasks (e.g., `widgettodo://today/task-id`) or validate malformed URLs.
- Risk: Future deep linking features (e.g., "share task" button) would require new code; current implementation is inflexible.
- Fix approach: Parse URL path and query parameters; support `widgettodo://tasks/{id}` to open a specific task detail view (once detail views exist).

---

*Concerns audit: 2026-07-17*
