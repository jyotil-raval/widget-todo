# External Integrations

**Analysis Date:** 2026-07-17

## APIs & External Services

**None currently deployed** — The application has zero external API dependencies. All features operate locally on the device using on-device storage and computation.

## Data Storage

**Databases:**
- SwiftData (local SQLite store)
  - File: `widget-todo.sqlite` in App Group container directory
  - Connection: Accessed via `SharedDataStore.shared.container` (`widget-todo/Shared/SharedDataStore.swift`)
  - Schema: Single model `TodoItem` with `TaskCategory` enum
  - No ORM needed; SwiftData handles persistence directly
  - Data replicated to widget extension via App Groups shared container
  - No backup/sync layer currently; planned CloudKit migration in Phase 2

**File Storage:**
- Local filesystem only via App Group container
  - Container identifier: `group.com.jyotil.widgettodo`
  - Access: `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)`
  - Both app and widget extension write to same SQLite file for synchronization

**Caching:**
- None — Widget uses in-memory snapshots fetched on each timeline refresh
- No background fetch caching or local HTTP cache

## Authentication & Identity

**Auth Provider:**
- None — No user authentication
- No remote sign-in or account system
- App operates as single-user, on-device only

## Monitoring & Observability

**Error Tracking:**
- None deployed — No Sentry, Fabric, or similar service

**Logs:**
- Console logging only (implicit via `print()` or Xcode debug console)
- No persistent logging or remote log aggregation
- App and widget failures are silent; no error reporting

## CI/CD & Deployment

**Hosting:**
- App Store only (planned) — No TestFlight, beta distribution, or custom hosting
- No server infrastructure required for runtime

**CI Pipeline:**
- None configured — All builds via Xcode locally
- No GitHub Actions, fastlane, or build automation
- Manual build and archive workflow

## Environment Configuration

**Required env vars:**
- None — All configuration via Xcode build settings and hardcoded entitlement identifiers

**Secrets location:**
- No secrets stored or used
- Development Team ID embedded in Xcode project (`DEVELOPMENT_TEAM = ZWRUGGAQG7`)
- Bundle IDs hardcoded in build settings:
  - `PRODUCT_BUNDLE_IDENTIFIER = com.jyotil.widgettodo` (main app)
  - `PRODUCT_BUNDLE_IDENTIFIER = com.jyotil.widgettodo.widget-todoWidget` (extension)
- App Groups identifier hardcoded: `group.com.jyotil.widgettodo` (`SharedDataStore.swift`, entitlements)

## Webhooks & Callbacks

**Incoming:**
- Deep link URL scheme: `widgettodo://` (app-to-app, widget-to-app)
  - Routes: `widgettodo://today`, `widgettodo://tomorrow`, `widgettodo://someday`, `widgettodo://completed`
  - Handler: `MainTabView.onOpenURL` (`widget_todoApp.swift`)
  - Used by widget for deep linking to specific tabs

**Outgoing:**
- Widget timeline reload: `WidgetCenter.shared.reloadAllTimelines()`
  - Called after migration (`MigrationService.swift`) or task completion (`ToggleTaskCompletionIntent.swift`)
  - No network component; triggers local widget refresh only

## Planned Integrations (Phase 2)

**CloudKit Sync** (future, not yet deployed):
- iCloud synchronization of `TodoItem` records across devices
- Configuration stub: `SharedDataStore.swift` lines 21–33
- Will require:
  1. CloudKit capability added to both targets
  2. `ModelConfiguration` updated with `cloudKitDatabase: .automatic`
  3. NSUbiquitousContainers entitlements configured
  4. CloudKit container identifier chosen (e.g., `iCloud.com.jyotil.widgettodo`)
  5. All `@Model` properties remain Codable-compatible
- Widget will NOT sync via CloudKit; remains local-only even after Phase 2

---

*Integration audit: 2026-07-17*
