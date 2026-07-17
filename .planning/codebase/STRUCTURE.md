# Codebase Structure

**Analysis Date:** 2026-07-17

## Directory Layout

```
widget-todo/                           # Main app target root
├── widget_todoApp.swift                # @main entry point, MainTabView, scenePhase migration
├── ContentView.swift                   # DEAD: SwiftData template boilerplate, not used
├── Item.swift                          # DEAD: SwiftData template boilerplate, not used
├── Models/
│   └── TodoItem.swift                  # SwiftData model, TaskCategory enum, assignedToTomorrowOn invariant
├── Views/
│   ├── TodayView.swift                 # Today tasks, 60s ghost rows, add/complete/delete
│   ├── TomorrowView.swift              # Tomorrow tasks, 60s ghost rows, migration invariant enforcement
│   ├── SomedayView.swift               # Someday pile, promote to today/tomorrow, multi-select
│   └── CompletedView.swift             # Archive of completed tasks sorted by completion date
├── Services/
│   └── MigrationService.swift          # promote tomorrow→today via startOfDay check, reload widget timelines
├── Shared/
│   └── SharedDataStore.swift           # Singleton ModelContainer, App Group SQLite store, CloudKit phase 2 notes
└── Assets.xcassets/                    # App icon, accent color

widget-todoWidget/                     # Widget extension target root (active, embedded in app)
├── widget_todoWidgetBundle.swift       # WidgetBundle entry, registers widget
├── widget_todoWidget.swift             # TimelineProvider, TodoWidgetEntry, 3 view sizes (Small/Med/Lg), TaskSnapshot
└── ToggleTaskCompletionIntent.swift    # AppIntent for widget completion button, triggers save + timeline reload
└── Assets.xcassets/                    # Widget icon, accent color, background

widget-todoExtension/                  # STALE SCAFFOLD (NOT BUILT)
├── widget_todoExtension.swift          # Default SimpleEntry template widget, ignore
├── widget_todoExtensionBundle.swift    # NOT in build, ignore
└── Assets.xcassets/                    # UNUSED

.planning/                             # Documentation (created by GSD)
└── codebase/                           # This directory
    ├── ARCHITECTURE.md                 # Pattern, layers, data flow
    ├── STRUCTURE.md                    # This file
    └── [other docs as generated]

widget-todo.xcodeproj/                 # Xcode project configuration
├── project.pbxproj                    # Build settings, targets, schemes
└── project.xcworkspace/                # Shared workspace

README.md                              # User-facing docs
CLAUDE.md                              # This file: build instructions, architecture notes, current constraints
```

## Directory Purposes

**`widget-todo/`** (Main App)
- Purpose: SwiftUI app source code, models, views, services, shared state.
- Contains: App entry point, 4 tab views, SwiftData model, service layer, data store wrapper.
- Key files: `widget_todoApp.swift` (entry), `Views/*.swift` (4 tabs), `Models/TodoItem.swift` (schema), `Services/MigrationService.swift` (logic), `Shared/SharedDataStore.swift` (store singleton).

**`widget-todoWidget/`** (Widget Extension)
- Purpose: Home screen widget implementation, active build target, embedded in app.
- Contains: Timeline provider, 3 size-specific views, widget intent handler.
- Key files: `widget_todoWidget.swift` (provider + views), `ToggleTaskCompletionIntent.swift` (completion intent).
- Note: This is a separate bundle but ships embedded in the main app binary; it shares the App Group container with the main app.

**`widget-todoExtension/`** (Stale Scaffold — Ignore)
- Purpose: Default Xcode template widget, **NOT a build target**.
- Contains: Example `SimpleEntry` widget, boilerplate.
- Ignore: Do NOT modify. Do NOT add code here. It's leftover from Xcode project creation and is not wired into the build.

**`Assets.xcassets/`** (Shared in Both Targets)
- Purpose: App icons, color sets, images.
- Note: Each target (app + widget) has its own `Assets.xcassets` directory with separate icon sets and accent colors.

## Key File Locations

**Entry Points:**
- `widget-todo/widget_todoApp.swift` - @main struct, window group, model container injection, scenePhase migration trigger
- `widget-todoWidget/widget_todoWidgetBundle.swift` - WidgetBundle registration (scaffolding; real widget is `widget_todoWidget.swift`)

**Configuration:**
- `CLAUDE.md` - Build instructions, architecture constraints, invariant documentation
- `widget-todo.xcodeproj/project.pbxproj` - Build settings, targets, schemes, entitlements (App Groups)
- `widget-todo/Shared/SharedDataStore.swift` - ModelContainer config, CloudKit phase-2 stubs

**Core Logic:**
- `widget-todo/Models/TodoItem.swift` - SwiftData model with TaskCategory enum and assignedToTomorrowOn invariant
- `widget-todo/Services/MigrationService.swift` - Tomorrow→Today promotion on startOfDay boundary
- `widget-todo/Shared/SharedDataStore.swift` - Singleton access to App Group SQLite store

**UI Views:**
- `widget-todo/Views/TodayView.swift` - Today tasks, 60-second ghost rows, add/complete/delete
- `widget-todo/Views/TomorrowView.swift` - Tomorrow tasks, invariant enforcement, 60-second ghosts
- `widget-todo/Views/SomedayView.swift` - Someday pile, promotion dialog, multi-select
- `widget-todo/Views/CompletedView.swift` - Archive view
- `widget-todoWidget/widget_todoWidget.swift` - Widget provider + Small/Medium/Large views

**Widget Interactivity:**
- `widget-todoWidget/ToggleTaskCompletionIntent.swift` - AppIntent for widget completion button

**Dead Code (Do Not Extend):**
- `widget-todo/ContentView.swift` - SwiftData template, superseded by MainTabView
- `widget-todo/Item.swift` - SwiftData template, superseded by TodoItem
- `widget-todoExtension/*` - Entire directory is stale scaffold, not built

## Naming Conventions

**Files:**
- **View files (PascalCase):** `TodayView.swift`, `TomorrowView.swift`, `SomedayView.swift`, `CompletedView.swift` — one file per view, file name matches struct name.
- **Model files (PascalCase):** `TodoItem.swift` — single model per file.
- **Service files (PascalCase):** `MigrationService.swift`, `ToggleTaskCompletionIntent.swift`.
- **Shared files (PascalCase):** `SharedDataStore.swift`.
- **App entry (snake_case):** `widget_todoApp.swift` — exception to PascalCase for @main struct (follows Xcode convention).
- **Bundle/configuration (snake_case):** `widget_todoWidgetBundle.swift`, `widget_todoWidget.swift` — widget-specific Xcode convention.

**Directories:**
- **PascalCase:** `Views/`, `Models/`, `Services/`, `Shared/`, `Assets.xcassets/` — clear functional grouping.
- **lowercase:** `widget-todo/`, `widget-todoWidget/`, `widget-todoExtension/` — Xcode target/bundle names.

**Types (PascalCase):**
- `MainTabView`, `TodayView`, `TomorrowView`, `SomedayView`, `CompletedView` — SwiftUI views.
- `TodoItem` — SwiftData model.
- `TaskCategory` — Enum.
- `MigrationService` — Service struct.
- `SharedDataStore` — Singleton class.
- `ToggleTaskCompletionIntent` — AppIntent struct.
- `TodoWidgetEntry`, `TodoWidgetProvider` — Widget types.
- `SmallWidgetView`, `MediumWidgetView`, `LargeWidgetView` — Widget size views.
- `GhostRow`, `TaskSnapshot` — Internal structs.

**Variables/Constants (camelCase):**
- `modelContext`, `allItems`, `todayItems`, `newTaskTitle`, `recentlyCompleted`, `assignedToTomorrowOn`, etc.
- `selectedTab`, `visibleGhosts`, `editMode`, `selection`, `promotingItem`.

**Struct/Enum Members (camelCase):**
- `TodoItem.title`, `TodoItem.category`, `TodoItem.isCompleted`, `TodoItem.completedAt`, `TodoItem.assignedToTomorrowOn`.
- `TaskCategory.today`, `.tomorrow`, `.someday`, `.completed`.

## Where to Add New Code

**New Feature (e.g., New Task Property):**
1. Add property to `TodoItem` in `widget-todo/Models/TodoItem.swift` — update the `@Model` class and `init`.
2. Add SwiftUI control in relevant view(s): `widget-todo/Views/*.swift`.
3. Update SwiftData fetch/filter logic if filtering by new property.
4. If the widget needs to display it, add to `TaskSnapshot` in `widget-todoWidget/widget_todoWidget.swift` and update `buildEntry()` to populate it.
5. Tests: No test files exist; verify in Xcode simulator or on device.

**New View/Tab (e.g., "Archived"):**
1. Create `widget-todo/Views/ArchivedView.swift` — follow the same structure as `TodayView` (NavigationStack, List, @Query, swipe actions).
2. Add tab in `MainTabView` in `widget-todo/widget_todoApp.swift:30–47` — add a `.tag(4)` and `.tabItem { Label(...) }` entry.
3. Add deep link case in `MainTabView.onOpenURL:48–56` if needed.
4. If widget should also display this category, add to `TodoWidgetEntry` fields and `TaskSnapshot` filtering in `widget-todoWidget/widget_todoWidget.swift:46–92`.

**New Service/Helper (e.g., Export, Backup):**
1. Create file in `widget-todo/Services/` — e.g., `ExportService.swift`.
2. Implement as a struct with static methods (like `MigrationService`).
3. Call from views or app entry point as needed.
4. If it touches the store, import `SwiftData` and pass in `ModelContext`.

**New Widget Intent (e.g., Delete Task):**
1. Create `widget-todoWidget/DeleteTaskIntent.swift` — follow the structure of `ToggleTaskCompletionIntent` (init, @Parameter, perform method).
2. Import `AppIntents`, `SwiftData`, `WidgetKit`.
3. In `perform()`, fetch the task, delete it via `context.delete(item)`, save, and call `WidgetCenter.shared.reloadAllTimelines()`.
4. Add a button in `LargeWidgetView` in `widget-todoWidget/widget_todoWidget.swift` — use `Button(intent: DeleteTaskIntent(...))`.

**New Shared Utility (e.g., Date Formatter):**
1. Create `widget-todo/Shared/DateFormatter.swift` or similar.
2. Implement as a utility struct with static methods.
3. Import from views/services as needed.

**Cross-Target Shared Code:**
- App and widget both need to access the same `TodoItem` model and `SharedDataStore` singleton.
- Both are defined in the **app** target (`widget-todo/`).
- The widget target has no separate copy — it imports from the app target.
- To verify: In Xcode, open widget-todoWidget target build phases → Link Binary With Libraries → ensure `widget-todo` (app) is listed.

## Special Directories

**`widget-todo.xcodeproj/`:**
- Purpose: Xcode project configuration.
- Generated: Partially (build artifacts in `DerivedData/`), but the `.pbxproj` file is version-controlled and manually edited (e.g., to add App Groups entitlements).
- Committed: Yes — `.pbxproj` is committed; `DerivedData/` and `.xcworkspace/xcuserdata/` are in `.gitignore`.

**`Assets.xcassets/`:**
- Purpose: App icon sets, color sets, images.
- Generated: No — user-created via Xcode UI or drag-and-drop.
- Committed: Yes.
- Note: App and widget have separate `Assets.xcassets/` because each target can have different icons.

**`widget-todoExtension/`:**
- Purpose: Stale scaffold from Xcode project template.
- Generated: Yes — Xcode created this when first scaffolding the project.
- Committed: Yes (but should be deleted in a cleanup phase).
- Do NOT add code here. This is not a build target.

**.planning/codebase/**
- Purpose: GSD-generated codebase analysis documents.
- Generated: Yes — created by the `/gsd:map-codebase` command.
- Committed: Yes — documents are committed to track the codebase structure over time.
- Update frequency: Can be re-generated after major refactors via `/gsd:map-codebase`.

---

*Structure analysis: 2026-07-17*
