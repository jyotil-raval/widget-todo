# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A native iOS todo app built widget-first (Swift 5.9+, SwiftUI, SwiftData, WidgetKit, AppIntents — no third-party dependencies). Tasks live in three buckets — Today, Tomorrow, Someday — plus a Completed tab, with automatic overnight migration and a home screen widget that can complete tasks without opening the app.

## Build & run

No CLI test suite or lint config exists in this repo — development happens in Xcode.

```bash
open widget-todo.xcodeproj
```

- Build/run via the **`widget-todo`** scheme (main app + widget extension embedded).
- Widget interactivity (`ToggleTaskCompletionIntent`) and widget previews require a physical device or the Xcode widget simulator — not fully testable in the iOS Simulator.
- `xcodebuild -list -project widget-todo.xcodeproj` enumerates targets/schemes if needed; there is no `-scheme test` target — the project has no test target configured.

### Required Xcode configuration (won't build without this)

1. App Groups capability on both the `widget-todo` and `widget-todoWidgetExtension` targets, group id `group.com.jyotil.widgettodo`.
2. Bundle IDs: main app `com.jyotil.widgettodo`, widget extension `com.jyotil.widgettodo.widget-todoWidget`.
3. URL scheme `widgettodo` registered in the main app's `Info.plist` (`CFBundleURLSchemes`).

## Architecture

### Two real targets, one stale scaffold directory

The project has exactly two Xcode targets: `widget-todo` (app) and `widget-todoWidgetExtension` (the widget, source in `widget-todoWidget/`). The `widget-todoExtension/` directory is leftover Xcode-template scaffold (default "😀" `SimpleEntry` widget) — **it is not a build target and not wired into the app.** Likewise `widget-todo/ContentView.swift` and `widget-todo/Item.swift` are the original SwiftData template files, superseded by `MainTabView` in `widget_todoApp.swift` and `TodoItem` in `Models/TodoItem.swift`, but not deleted. Don't extend either; treat them as dead code unless asked to clean them up.

### Shared data store (App Groups, not CloudKit yet)

Both the app and the widget extension read/write the *same* SwiftData store via an App Group container, wired through the singleton `SharedDataStore.shared.container` (`widget-todo/Shared/SharedDataStore.swift`):

```swift
FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.jyotil.widgettodo")?
    .appendingPathComponent("widget-todo.sqlite")
```

There is no server/API layer — this App Group file *is* the sync mechanism between app and widget. A future CloudKit sync phase is stubbed with comments directly in `SharedDataStore.swift`'s `init` — read them before touching that file; the widget extension is explicitly documented to stay on the local store even after CloudKit lands (it will require a schema migration at that point).

The widget extension only ever mutates data through `ToggleTaskCompletionIntent` (an `AppIntent`) — it does not otherwise write to the store directly.

### Data model and the `assignedToTomorrowOn` invariant

`TodoItem` (`widget-todo/Models/TodoItem.swift`) has a `TaskCategory` (`.today` / `.tomorrow` / `.someday` / `.completed`) and an `assignedToTomorrowOn: Date?` field that drives migration. The invariant, enforced by hand at every write site (`TodayView`, `MigrationService`, `ToggleTaskCompletionIntent`, etc. — there's no didSet/computed enforcement):

- Set to `startOfDay(today)` the moment an item enters `.tomorrow`.
- Cleared to `nil` the moment an item leaves `.tomorrow` (completed, moved to another bucket, migrated to `.today`).
- Never set for any other category.

When adding a new place that changes `category`, update `assignedToTomorrowOn` to match this invariant — nothing else will catch a violation.

### Migration flow

`MigrationService.migrate(in:)` (`widget-todo/Services/MigrationService.swift`) promotes `.tomorrow` items whose `assignedToTomorrowOn` predates today's start-of-day to `.today`, clears the field, saves, and calls `WidgetCenter.shared.reloadAllTimelines()`. It's invoked from two independent places that must both keep working:

- The app, on `scenePhase` becoming `.active` (`widget_todoApp.swift`).
- The widget's `TimelineProvider.getTimeline` (`widget-todoWidget/widget_todoWidget.swift`), since the widget can refresh while the app isn't running.

### Widget: three sizes, one entry type

`widget_todoWidget.swift` defines a single `TodoWidgetProvider` feeding `TodoWidgetEntry`, then dispatches by `@Environment(\.widgetFamily)` in `widget_todoWidgetEntryView`:

- **Small**: top 3 Today tasks, whole widget is a `widgetURL` deep link (`widgettodo://today`), completed tasks hidden immediately.
- **Medium**: top 5 Today tasks, per-row interactive `Button(intent: ToggleTaskCompletionIntent(...))` (same completion mechanism as Large), completed tasks hidden immediately.
- **Large**: adaptive row layout (budget calibrated to ~14 rows, see `LargeWidgetView.sections`'s `maxRows`) that fills from Today → Tomorrow → Someday, Today rows are interactive `Button(intent: ToggleTaskCompletionIntent(...))`, and completed-within-60s Today tasks render as strikethrough "ghost" rows instead of disappearing (`recentlyCompletedToday` / `recentlyCompletedIDs`) — ghost rows count toward Today's share of the row budget.

The timeline refreshes every minute (`policy: .after(nextRefresh)`) specifically so those 60-second ghost rows expire on schedule.

### App-side 60s strikethrough mirrors the widget

`TodayView` reimplements the same "completed items linger for 60s, strikethrough, then vanish" behavior locally with a `recentlyCompleted: [GhostRow]` array and a polling `.task { Task.sleep(2s) }` loop, rather than relying on `isCompleted`/`category` alone — because once `completeItem` sets `category = .completed`, the `@Query`-filtered `todayItems` would otherwise drop the row instantly. If you touch completion behavior, check both `TodayView.completeItem` (app) and `ToggleTaskCompletionIntent.perform` (widget) — they duplicate the same category/timestamp mutation independently.

### Deep linking

`MainTabView.onOpenURL` (`widget_todoApp.swift`) switches on `url.host` (`today` / `tomorrow` / `someday` / `completed`) to select a tab — this is the landing point for all widget `widgetURL`/`Link` taps.
