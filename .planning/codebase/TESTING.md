# Testing Patterns

**Analysis Date:** 2026-07-17

## Test Framework

**Status:** Not applicable — no automated test suite exists

**Important Context from CLAUDE.md:**
> "No CLI test suite or lint config exists in this repo — development happens in Xcode."

Development and testing occur exclusively in Xcode GUI:
- Build/run via **`widget-todo`** scheme (main app + widget extension embedded)
- Widget interactivity (`ToggleTaskCompletionIntent`) and widget previews require physical device or Xcode widget simulator
- Widget functionality is **not fully testable** in the iOS Simulator
- No `-scheme test` target exists in the Xcode project
- No XCTest, XCTest Dynamic Overlay, or other unit testing framework configured

**Why no automated tests:**
- Early-stage native iOS app (Swift 5.9+ SwiftUI app)
- Strong dependency on SwiftUI previews and Xcode widget simulator for validation
- Widget extension code cannot be thoroughly tested without physical device or simulator widget runtime
- App logic is tightly coupled to SwiftUI view lifecycle and SwiftData queries

## Test File Organization

**Location:** Not applicable — no test files exist

**Verification:**
```bash
find /Users/devilstorm/Documents/Workspace/Apple/widget-todo -name "*Test*" -o -name "*test*"
# Returns: (no output)
```

If tests were added, they would follow standard iOS conventions:
- Test files co-located in same targets as source (e.g., `widget-todoTests` target)
- Naming: `[SourceFile]Tests.swift` or `[SourceFile]Spec.swift`

## Xcode-Based Testing (Current Practice)

**Manual Testing Approach:**

**App Testing:**
1. Open `widget-todo.xcodeproj` in Xcode
2. Select **`widget-todo`** scheme
3. Build/run on simulator or device
4. Navigate through views, verify state transitions
5. Test deep linking via URL scheme `widgettodo://` (registered in Info.plist)

**Widget Testing:**
1. Open Xcode
2. Select **`widget-todoWidgetExtension`** scheme
3. Run on physical device or use Xcode widget simulator (13.5+)
4. Validate visual layout for small/medium/large sizes
5. Test interactive button (`ToggleTaskCompletionIntent`) on device only

**Preview Testing:**
- SwiftUI Canvas previews used for rapid view feedback
- Widget bundle includes `placeholder()` method with hardcoded test data
- Location: `widget-todoWidget/widget_todoWidget.swift:28-40`

## Test Structure (Hypothetical XCTest Pattern)

If XCTest were added, the structure would likely follow this pattern based on app architecture:

```swift
// Hypothetical structure (not implemented)
import XCTest
@testable import widget_todo

final class TodoItemModelTests: XCTestCase {
    func testTodoItemInitialization() {
        let item = TodoItem(title: "Test task", category: .today)
        XCTAssertEqual(item.title, "Test task")
        XCTAssertEqual(item.category, .today)
        XCTAssertFalse(item.isCompleted)
    }
    
    func testAssignedToTomorrowOnInvariant() {
        let tomorrow = TodoItem(title: "Future task", category: .tomorrow)
        XCTAssertNotNil(tomorrow.assignedToTomorrowOn)
        
        let today = TodoItem(title: "Today task", category: .today)
        XCTAssertNil(today.assignedToTomorrowOn)
    }
}
```

## Mocking

**Framework:** Not applicable — no tests exist

**If mocking were needed:**
- Mock `ModelContext` for SwiftData queries
- Mock `WidgetCenter` for timeline refresh calls
- Use `@testable import` to access internal types

**Current mocking approach:** None; `SharedDataStore.shared` singleton directly accesses live SQLite file

## Fixtures and Factories

**Test Data:** None implemented

**Placeholder data exists only in widget previews:**
- Location: `widget-todoWidget/widget_todoWidget.swift:28-40`
- Hard-coded TaskSnapshots for preview rendering
- Example:
```swift
TodoWidgetEntry(
    date: Date(),
    todayTasks: [
        TaskSnapshot(id: UUID(), title: "Review pull request"),
        TaskSnapshot(id: UUID(), title: "Call dentist"),
    ],
    recentlyCompletedToday: [],
    tomorrowTasks: [TaskSnapshot(id: UUID(), title: "Team standup")],
    somedayTasks: [TaskSnapshot(id: UUID(), title: "Read that book")]
)
```

**If factory pattern were adopted:**
- Factory for `TodoItem` with common categories
- Factory for `TaskSnapshot` with UUIDs

## Coverage

**Requirements:** Not tracked — no coverage metrics

**Status:** 0% (no automated tests)

**View Coverage Gaps:**
- `TodayView` - No unit tests for `completeItem()` logic
- `TomorrowView` - No unit tests for `promote()` and multi-select behavior
- `SomedayView` - No unit tests for `promoteSelected()` logic
- `CompletedView` - No sorting/filtering tests
- `MigrationService` - No automated migration tests
- `ToggleTaskCompletionIntent` - No widget intent execution tests

**Why coverage is zero:**
- Xcode does not run automated tests for this project
- All logic validation is manual (QA through UI)
- Migration and widget intent logic are verified by running the app/widget

## Test Types (Not Implemented)

**Unit Tests:**
- Would test model initialization, invariants, state mutations
- Would verify filtering/sorting logic in services
- Example target: `widget-todoTests`

**Integration Tests:**
- Would test SwiftData persistence across app/widget boundary
- Would verify App Group container access and data sync
- Would test migration service with real SQLite database

**E2E/UI Tests:**
- Would use XCUITest framework
- Would automate user flows (add task, complete task, migrate, etc.)
- Not practical due to widget testing limitations

## Validation Approach (Current)

**Manual Testing Checklist (Inferred):**

**App Functionality:**
- [ ] Add task to Today/Tomorrow/Someday
- [ ] Complete task (verify 60s strikethrough ghost row)
- [ ] Delete task
- [ ] Move task between categories (Someday → Today/Tomorrow)
- [ ] Verify migration overnight (assign tomorrow date, wait, test next day)

**Widget Functionality:**
- [ ] Small widget: top 3 today tasks visible, tap opens app to Today
- [ ] Medium widget: top 5 today tasks with per-row deep links
- [ ] Large widget: adaptive 7-row layout, interactive completion buttons
- [ ] 60s ghost rows: complete task, verify strikethrough appears and vanishes after 60s
- [ ] Widget refresh: verify 1-minute refresh interval

**Data Sync:**
- [ ] Complete task in app, verify reflects in widget within one refresh cycle
- [ ] Complete task in widget, verify reflects in app after re-open

## Recommendations for Future Testing

If automated testing is added:

1. **Add XCTest target** (`widget-todoTests`)
   - Test model invariants: `assignedToTomorrowOn` field rules
   - Test `MigrationService.migrate()` with pre-set dates
   - Test `TodoItem` initialization with all categories

2. **Test critical paths:**
   - Data persistence through App Group container
   - Migration logic (promote `.tomorrow` to `.today` when date passes)
   - Category transitions and `assignedToTomorrowOn` mutations

3. **Widget testing challenges:**
   - `ToggleTaskCompletionIntent.perform()` requires simulator or physical device
   - Use `@testable import` with mock `SharedDataStore` if possible
   - Consider separate widget integration tests that run on device

4. **Snapshot testing (optional):**
   - Use library like `SnapshotTesting` for widget UI validation
   - Test all three widget sizes with various data states

---

*Testing analysis: 2026-07-17*
