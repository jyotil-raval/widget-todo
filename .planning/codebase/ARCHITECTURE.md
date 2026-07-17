<!-- refreshed: 2026-07-17 -->
# Architecture

**Analysis Date:** 2026-07-17

## System Overview

```text
┌─────────────────────────────────────────────────────────────┐
│                   SwiftUI UI Layer                           │
├──────────────────┬──────────────────┬───────────────────────┤
│   MainTabView    │   Widget Views   │   Intent Handlers     │
│  (4 tabs)        │  (Small/Med/Lg)  │  (ToggleCompletion)   │
│  `widget_todoApp`│ `widget_todoWidget`│ `ToggleTaskCompletion`│
└────────┬─────────┴────────┬─────────┴──────────┬────────────┘
         │                  │                     │
         ▼                  ▼                     ▼
┌─────────────────────────────────────────────────────────────┐
│              Service & Logic Layer                           │
│         `Services/MigrationService.swift`                    │
│  (Promotes Tomorrow→Today, reloads widget timelines)         │
└────────┬───────────────────────────────────────────────────┘
         │
         ▼
┌─────────────────────────────────────────────────────────────┐
│  SwiftData Store (App Group Shared SQLite)                  │
│  `widget-todo.sqlite` in group.com.jyotil.widgettodo        │
│  Accessed via `SharedDataStore.shared.container`            │
└─────────────────────────────────────────────────────────────┘
```

## Component Responsibilities

| Component | Responsibility | File |
|-----------|----------------|------|
| **MainTabView** | Tab navigation, deep link routing, completed badge | `widget-todo/widget_todoApp.swift:21–58` |
| **TodayView** | Display & create today tasks, render 60s strikethrough ghosts | `widget-todo/Views/TodayView.swift` |
| **TomorrowView** | Display & create tomorrow tasks, enforce assignedToTomorrowOn invariant | `widget-todo/Views/TomorrowView.swift` |
| **SomedayView** | Display & create someday tasks, promote to today/tomorrow with multi-select | `widget-todo/Views/SomedayView.swift` |
| **CompletedView** | Display completed tasks with completion timestamp | `widget-todo/Views/CompletedView.swift` |
| **TodoWidgetProvider** | Build timeline entry, trigger migration on refresh | `widget-todoWidget/widget_todoWidget.swift:27–92` |
| **SmallWidgetView** | 3 today tasks, widget-level deep link to today tab | `widget-todoWidget/widget_todoWidget.swift:112–138` |
| **MediumWidgetView** | 5 today tasks, per-row deep links to today tab | `widget-todoWidget/widget_todoWidget.swift:142–171` |
| **LargeWidgetView** | 7-row adaptive layout (Today→Tomorrow→Someday), interactive completion buttons | `widget-todoWidget/widget_todoWidget.swift:175–291` |
| **ToggleTaskCompletionIntent** | Widget button intent, marks task completed & reloads timelines | `widget-todoWidget/ToggleTaskCompletionIntent.swift` |
| **TodoItem** | SwiftData model, defines TaskCategory enum and assignedToTomorrowOn invariant | `widget-todo/Models/TodoItem.swift` |
| **MigrationService** | Promotes tomorrow→today via startOfDay check, clears assignedToTomorrowOn | `widget-todo/Services/MigrationService.swift` |
| **SharedDataStore** | Singleton ModelContainer wrapping App Group SQLite store | `widget-todo/Shared/SharedDataStore.swift` |

## Pattern Overview

**Overall:** MVVM with SwiftUI + SwiftData, two-target shared-data architecture.

**Key Characteristics:**
- **Dual-target design:** Main app and widget extension read/write the same SwiftData store via App Group container, no server sync yet (CloudKit phase 2 stubbed in `SharedDataStore.swift:20–33`).
- **Manual invariant management:** `assignedToTomorrowOn` field must be set to `startOfDay(today)` when entering `.tomorrow`, cleared when leaving. No didSet/computed enforcement — invariant is enforced by hand at every write site.
- **Timeline-driven widget refresh:** Widget runs `MigrationService.migrate` on every timeline build, so it can promote tomorrow→today without the app running. App also migrates on `scenePhase.active`.
- **60-second ghost row duplication:** Completed tasks linger for 60s with strikethrough on both app (via local polling in `TodayView`/`TomorrowView`) and widget (via 1-minute timeline refresh), then vanish. This is intentional but duplicated across both targets.

## Layers

**Presentation Layer (SwiftUI Views):**
- Purpose: Render task lists by category, accept user input (add/complete/delete/move), deep link routing.
- Location: `widget-todo/Views/`, `widget-todoWidget/widget_todoWidget.swift` (widget size dispatchers).
- Contains: SwiftUI `View` structs, `@Query` for SwiftData fetching, `@State` for local UI state (e.g., ghost rows, edit mode).
- Depends on: SwiftData `@Query`, `@Environment(\.modelContext)`, `SharedDataStore`, `MigrationService` (app only, for migration on app open).
- Used by: App and widget extension entry points.

**Service Layer (Business Logic):**
- Purpose: Encapsulate multi-step workflows that span models (e.g., migration logic, intent handling).
- Location: `widget-todo/Services/MigrationService.swift`, `widget-todoWidget/ToggleTaskCompletionIntent.swift`.
- Contains: `MigrationService.migrate`, `ToggleTaskCompletionIntent.perform`.
- Depends on: SwiftData `ModelContext`, `FetchDescriptor`, `WidgetKit.WidgetCenter`.
- Used by: App entry point (`scenePhase.active`), widget provider (`getTimeline`), widget intent button.

**Data Layer (Models & Store):**
- Purpose: Define data schema, manage shared SQLite store, provide fetch/insert/update/delete.
- Location: `widget-todo/Models/TodoItem.swift`, `widget-todo/Shared/SharedDataStore.swift`.
- Contains: SwiftData `@Model`, `TaskCategory` enum, singleton `SharedDataStore` with `ModelContainer`.
- Depends on: SwiftData, FileManager App Group container.
- Used by: All layers above (views, services).

## Data Flow

### Primary Request Path (User adds task)

1. User taps "Add task" in `TodayView`/`TomorrowView`/`SomedayView` (`widget-todo/Views/*.swift:add*` methods).
2. View calls `modelContext.insert(TodoItem(title:category:))` — constructor sets `assignedToTomorrowOn = startOfDay(today)` if category == `.tomorrow` (`widget-todo/Models/TodoItem.swift:22–31`).
3. SwiftData auto-saves via `@Environment(\.modelContext)`, SQLite updated in App Group container.
4. `@Query` filtered results re-run, view updates.
5. Widget timeline invalidated; `getTimeline` rebuilds entry next refresh cycle.

### Primary Request Path (User completes task on app)

1. User swipes left, taps "Done" in `TodayView` or `TomorrowView` (`widget-todo/Views/*.swift:completeItem`).
2. View appends to `recentlyCompleted: [GhostRow]`, sets `item.isCompleted=true`, `item.completedAt=Date()`, `item.category=.completed`, clears `assignedToTomorrowOn` if was `.tomorrow`.
3. SwiftData saves, `@Query` updates, view renders strikethrough ghost row.
4. Background `Task.sleep(2s)` loop removes ghosts older than 60s.
5. Widget timeline invalidated; `getTimeline` detects `recentlyCompleted` tasks and renders them strikethrough for 60s.

### Primary Request Path (User completes task on widget)

1. User taps task button in large widget → fires `ToggleTaskCompletionIntent(taskID:)` (`widget-todoWidget/ToggleTaskCompletionIntent.swift:17–38`).
2. Intent fetches all items, finds target by UUID, sets `isCompleted=true`, `completedAt=Date()`, `category=.completed`, clears `assignedToTomorrowOn`.
3. Intent saves context, calls `WidgetCenter.shared.reloadAllTimelines()`.
4. Widget timeline rebuilds, renders strikethrough ghost rows for 60s, then vanishes on next minute-refresh.

### Migration Flow (Overnight → Today)

1. **App trigger:** `widget_todoApp.swift:13–16` observes `scenePhase` becoming `.active`, calls `MigrationService.migrate(in:context)`.
2. **Widget trigger:** `TodoWidgetProvider.getTimeline:46–52` always calls `MigrationService.migrate(in:)` before building entry (so widget can promote even if app hasn't run).
3. **Migration logic:** `MigrationService.migrate` (`widget-todo/Services/MigrationService.swift:6–26`):
   - Fetches all items with `category == .tomorrow`.
   - For each, checks if `assignedToTomorrowOn < startOfDay(today)` (i.e., was set yesterday or earlier).
   - If true: sets `category = .today`, clears `assignedToTomorrowOn = nil`, marks `didChange = true`.
   - If any changes, saves context and calls `WidgetCenter.shared.reloadAllTimelines()`.
4. **Result:** Tomorrow tasks older than 1 day move to Today, widget reflects changes on next timeline refresh.

### Widget Timeline Refresh

1. `TodoWidgetProvider.getTimeline` is called by WidgetKit (user adds home screen widget, system refresh, 1-minute policy expiry).
2. Runs `MigrationService.migrate(in:container.mainContext)` — **this is how widget can promote overnight tasks without app running.**
3. Calls `buildEntry()` to snapshot current state: count today/tomorrow/someday tasks, find tasks completed in last 60s.
4. Returns `Timeline(entries: [entry], policy: .after(nextRefresh))` where nextRefresh = now + 1 minute. This 60-second policy ensures ghost rows expire on schedule.
5. `widget_todoWidgetEntryView` dispatches by `@Environment(\.widgetFamily)` to `SmallWidgetView` / `MediumWidgetView` / `LargeWidgetView`.

**State Management:**
- **Persistent state:** All task data lives in SwiftData store (App Group SQLite). No in-memory caches.
- **Transient state:** 60-second ghost rows are stored in-memory in `recentlyCompleted: [GhostRow]` local `@State` on app-side views, and derived on-the-fly in widget timeline (no state needed, just a timestamp check).
- **Invariant enforcement:** `assignedToTomorrowOn` is never auto-set by SwiftData (no didSet). Must be manually maintained at every category change site.

## Key Abstractions

**TodoItem:**
- Purpose: SwiftData model representing a single task. Encapsulates all task metadata: title, notes, category, completion state, dates.
- File: `widget-todo/Models/TodoItem.swift`.
- Pattern: SwiftData `@Model` with manual invariant — only `.tomorrow` carries `assignedToTomorrowOn`, all other categories must have it nil.

**TaskCategory Enum:**
- Purpose: Categorical bucketing of tasks (today / tomorrow / someday / completed). Used for filtering and routing.
- File: `widget-todo/Models/TodoItem.swift:4–9`.
- Pattern: Swift `enum` with `String` & `Codable` conformance (for future CloudKit compat).

**SharedDataStore Singleton:**
- Purpose: Centralized access to SwiftData ModelContainer. Wraps App Group SQLite file.
- File: `widget-todo/Shared/SharedDataStore.swift`.
- Pattern: Singleton instance (`static let shared`), private init, lazy ModelContainer creation. Embeds CloudKit phase-2 notes for future sync.

**GhostRow (local struct in TodayView/TomorrowView):**
- Purpose: Capture completed task snapshot for 60-second strikethrough rendering.
- File: `widget-todo/Views/TodayView.swift:103–107`, `TomorrowView.swift:104–108`.
- Pattern: Local private struct, not a model. Holds id, title, completedAt timestamp for local state only.

**TaskSnapshot (widget snapshot in widget_todoWidget.swift):**
- Purpose: Immutable snapshot of a task at timeline-build time (id, title only). Used to build widget entry.
- File: `widget-todoWidget/widget_todoWidget.swift:20–23`.
- Pattern: Struct, Identifiable via id, no category/dates (just what the widget needs to render).

## Entry Points

**App:**
- Location: `widget-todo/widget_todoApp.swift:4–18`.
- Triggers: Xcode "Run" on main app scheme, or user opens app icon.
- Responsibilities: Instantiate `MainTabView`, inject `SharedDataStore.shared.container` model container, observe `scenePhase` and trigger migration on `.active`, define window group.

**Widget:**
- Location: `widget-todoWidget/widget_todoWidgetBundle.swift` (bundle entry), `widget-todoWidget/widget_todoWidget.swift:315–327` (configuration).
- Triggers: WidgetKit system (user adds home screen widget, 1-minute timeline refresh, explicit reload via `WidgetCenter.reloadAllTimelines()`).
- Responsibilities: Define widget family support (small/medium/large), provide timeline provider (`TodoWidgetProvider`), configure display name & description.

**Deep Link Routing:**
- Location: `widget-todo/widget_todoApp.swift:48–56` (`MainTabView.onOpenURL`).
- Triggers: User taps widget button (widgetURL) or Link in widget, or any URL scheme `widgettodo://`.
- Responsibilities: Switch on URL host (today / tomorrow / someday / completed) and set selected tab index.

**Widget Intent:**
- Location: `widget-todoWidget/ToggleTaskCompletionIntent.swift:17–38`.
- Triggers: User taps "Done" button on task row in large widget.
- Responsibilities: Fetch task by UUID, mark completed, reload timelines.

## Architectural Constraints

- **Threading:** SwiftUI is main-thread only. SwiftData `ModelContext` is scoped to main thread in this codebase (accessed via `@Environment(\.modelContext)` in views, `SharedDataStore.shared.container.mainContext` in services/intents). No background threads or concurrent model contexts used.
- **Global state:** `SharedDataStore.shared` is a singleton, holds the only `ModelContainer` instance. This is intentional and necessary for App Group sharing.
- **Manual invariant:** The `assignedToTomorrowOn` field must be kept in sync with category changes by hand. No computed property, no didSet observer. **Every place that changes `.category` must also update `assignedToTomorrowOn`** — currently in `TodoItem.init` (`Models/TodoItem.swift:30`), `TodayView.completeItem`, `TomorrowView.completeItem` & `addTask`, `SomedayView.promote` (both single & multi), and `ToggleTaskCompletionIntent.perform`. If you add a new category-change site, update the invariant there or the migration logic will fail.
- **Circular imports:** None detected. App and widget are separate targets; `widget-todo/` code is not imported into `widget-todoWidget/`.
- **Widget limitation:** Widget extension cannot write to store directly except through `AppIntent` (ToggleTaskCompletionIntent). All other writes happen from the app.
- **60-second policy hard-coded:** Widget timeline refresh is set to 1 minute (60 seconds), to match the app-side ghost row timeout. Changing one without the other will cause visual inconsistency.

## Anti-Patterns

### Duplicated 60-Second Ghost Row Logic

**What happens:** The logic to show completed tasks as strikethrough for 60 seconds is implemented twice — once in `TodayView` (polling loop + local state) and once in `TomorrowView` (identical), and a third time implicitly in the widget (via the 1-minute timeline refresh + `recentlyCompleted` snapshot in `getTimeline`).

**Why it's wrong:** Duplication increases maintenance burden. If you change completion behavior, you must remember to update all three places. The app-side implementations have slightly different variable names (`recentlyCompleted` vs. `visibleGhosts` filter) which is confusing.

**Do this instead:** Extract the 60-second logic into a helper utility. For example:
```swift
func shouldShowAsGhost(completedAt: Date) -> Bool {
    return Date().timeIntervalSince(completedAt) <= 60
}
```
Place this in `widget-todo/Services/` and reuse it in both views. Document that the widget timeline's 1-minute refresh policy must remain in sync.

### Manual Invariant Enforcement on assignedToTomorrowOn

**What happens:** Every place that assigns a task to a new category must also manually set or clear `assignedToTomorrowOn`. There's no compile-time check or didSet observer to enforce this.

**Why it's wrong:** It's easy to forget. If someone adds a new promotion flow in SomedayView and forgets to set `assignedToTomorrowOn`, the migration logic will fail to promote the task the next day, and the bug is silent.

**Do this instead:** Replace manual enforcement with a computed property or a didSet observer:
```swift
var category: TaskCategory {
    didSet {
        assignedToTomorrowOn = (category == .tomorrow)
            ? Calendar.current.startOfDay(for: Date())
            : nil
    }
}
```
This guarantees the invariant is always satisfied. Note: this requires measuring the performance impact on SwiftData mutation (likely negligible), and CloudKit sync (Phase 2) may need schema migration if it changes the field semantics.

### Widget-Only Completion Throttling

**What happens:** The widget extension can only mark tasks complete via `ToggleTaskCompletionIntent`. There's no way to delete or move tasks from the widget. So the widget and app have asymmetric capabilities.

**Why it's wrong:** User expectations may not align. A widget that looks interactive but only does one thing can feel limited.

**Do this instead:** At Phase 2 or Phase 3, add more `AppIntent` handlers (DeleteTaskIntent, MoveTaskIntent) in the widget extension, and add interactive buttons for those operations in `LargeWidgetView`.

---

*Architecture analysis: 2026-07-17*
