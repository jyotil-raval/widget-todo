# widget-todo

A native iOS todo app built widget-first. Tasks live in three buckets — Today, Tomorrow, Someday — with automatic overnight migration and a home screen widget that lets you complete tasks without opening the app.

---

## Features

### App

- **Three task buckets** — Today, Tomorrow, Someday + Completed tab
- **Automatic migration** — Tomorrow tasks promote to Today overnight, driven by `assignedToTomorrowOn`
- **Someday promotion** — single swipe or bulk Edit mode to move tasks to Today or Tomorrow
- **60-second strikethrough** — completed tasks animate out rather than disappearing instantly
- **Inline add** — bottom input bar on Today, Tomorrow, and Someday, no modal required

### Widget

- **Small** — top 3 Today tasks, tap to open app
- **Medium** — top 5 Today tasks, tap to open app
- **Large** — adaptive layout filling Today → Tomorrow → Someday rows, interactive completion via AppIntents

---

## Tech Stack

| Layer         | Technology                                 |
| ------------- | ------------------------------------------ |
| Language      | Swift 5.9+                                 |
| UI            | SwiftUI                                    |
| Data          | SwiftData                                  |
| Widget        | WidgetKit                                  |
| Interactivity | AppIntents                                 |
| Shared store  | App Groups (`group.com.jyotil.widgettodo`) |
| Dependencies  | None — Apple-native stack only             |

---

## Project Structure

```
widget-todo/
├── widget-todo.xcodeproj
├── widget-todo/
│   ├── widget_todoApp.swift          # Entry point, TabView, migration trigger
│   ├── Models/
│   │   └── TodoItem.swift            # SwiftData model + TaskCategory enum
│   ├── Shared/
│   │   └── SharedDataStore.swift     # ModelContainer via App Groups URL
│   ├── Services/
│   │   └── MigrationService.swift    # Tomorrow → Today overnight migration
│   └── Views/
│       ├── TodayView.swift
│       ├── TomorrowView.swift
│       ├── SomedayView.swift
│       └── CompletedView.swift
└── widget-todoWidget/
    ├── widget_todoWidget.swift        # All 3 widget sizes
    └── ToggleTaskCompletionIntent.swift
```

---

## Setup Prerequisites

Before building, ensure the following are configured in Xcode:

1. **App Groups** enabled on both targets:
   - `widget-todo` target → Signing & Capabilities → App Groups → `group.com.jyotil.widgettodo`
   - `widget-todoWidgetExtension` target → same
2. **Bundle IDs**:
   - Main app: `com.jyotil.widgettodo`
   - Widget extension: `com.jyotil.widgettodo.widget-todoWidget`
3. **URL scheme** registered in main app `Info.plist`:
   - `CFBundleURLSchemes: ["widgettodo"]`

---

## Data Model

```swift
enum TaskCategory: String, Codable, CaseIterable {
    case today
    case tomorrow
    case someday
    case completed
}

@Model class TodoItem {
    var id: UUID
    var title: String
    var notes: String
    var category: TaskCategory
    var isCompleted: Bool
    var createdAt: Date
    var completedAt: Date?
    var assignedToTomorrowOn: Date?   // Migration trigger — Tomorrow only
}
```

### assignedToTomorrowOn invariant

- Assigned to `.tomorrow` → set to `startOfDay(today)`
- Moved away from `.tomorrow` → set to `nil`
- Never set for any other category

---

## Widget Behaviour

| Surface              | Completed task behaviour                             |
| -------------------- | ---------------------------------------------------- |
| Small widget         | Hidden immediately                                   |
| Medium widget        | Hidden immediately                                   |
| Large widget         | 60-second strikethrough, then hidden                 |
| App (Today/Tomorrow) | Strikethrough for 60 seconds, moves to Completed tab |

---

## Shared Data Store

Both the app and widget extension read from the same SwiftData store via App Groups:

```swift
FileManager.default.containerURL(
    forSecurityApplicationGroupIdentifier: "group.com.jyotil.widgettodo"
)?.appendingPathComponent("widget-todo.sqlite")
```

Widget extension does **not** write directly to the store except via `ToggleTaskCompletionIntent`.

---

## Roadmap

### Phase 1 — Local (current)

- [x] Xcode project scaffold
- [x] App Groups configured
- [x] SwiftData model + shared store
- [x] Four tab views
- [x] Migration service
- [x] Widget (small, medium, large)
- [x] AppIntents interactive completion

### Phase 2 — iCloud Sync (future)

CloudKit + SwiftData sync via `ModelConfiguration` with `cloudKitDatabase`.

> **Note:** Widget extension will NOT sync via CloudKit. It reads from the shared local store only. Existing local SwiftData records will require migration to the CloudKit schema when Phase 2 is implemented.

---

## Local Development

```bash
# Clone
git clone git@github.com:jyotil-raval/widget-todo.git
cd widget-todo

# Open in Xcode
open widget-todo.xcodeproj
```

Select the `widget-todo` scheme → build to simulator or device.

> Widget previews require running on a physical device or using the Xcode widget simulator. Interactive AppIntents completion requires a physical device.
