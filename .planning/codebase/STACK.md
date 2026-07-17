# Technology Stack

**Analysis Date:** 2026-07-17

## Languages

**Primary:**
- Swift 5.0 (SWIFT_VERSION in Xcode build config) — All source code, app and widget extension

**Secondary:**
- None — Pure Swift codebase

## Runtime

**Environment:**
- iOS 26.5 (IPHONEOS_DEPLOYMENT_TARGET) — Universal app, supports iPad and iPhone

**Package Manager:**
- No external package manager — Apple-native stack only, zero third-party dependencies

## Frameworks

**Core (Apple-native):**
- SwiftUI — Declarative UI framework for app and widget interfaces (`widget-todo/widget_todoApp.swift`, `widget-todoWidget/widget_todoWidget.swift`)
- SwiftData — Local data persistence via App Groups container (`widget-todo/Shared/SharedDataStore.swift`)

**Widget-specific:**
- WidgetKit — Home screen widget framework for small/medium/large widget family support (`widget-todoWidget/widget_todoWidget.swift`)
- AppIntents — Interactive widget actions; powers `ToggleTaskCompletionIntent` for in-widget task completion (`widget-todoWidget/ToggleTaskCompletionIntent.swift`)

**Foundation:**
- Foundation — Calendar, Date, UUID, FileManager (implicitly used throughout)

## Key Dependencies

**Critical (all Apple frameworks, built-in):**
- SwiftUI — Required for all UI rendering in both app and widget
- SwiftData — Single source of truth for data persistence; used in both targets
- WidgetKit — Required for widget configuration and timeline support
- AppIntents — Enables interactive widget button intents; no fallback without this

## Configuration

**Environment:**
- No environment variables or `.env` files used
- Configuration entirely via Xcode build settings and entitlements
- App Groups identifier (hardcoded): `group.com.jyotil.widgettodo`

**Build:**
- Xcode 26.5 (LastUpgradeCheck in project.pbxproj)
- Two targets in single project:
  1. `widget-todo` (iOS Application) — main app
  2. `widget-todoWidgetExtension` (App Extension) — home screen widget
- File synchronization: Both targets share source from common directories (`Models/`, `Shared/`, `Services/`) via Xcode's file system synchronization with exceptions

**Build Phases:**
- Sources phase (file sync, no manual list)
- Frameworks phase (SwiftUI, WidgetKit for extension; none for main app)
- Resources phase (none defined)
- Embed Foundation Extensions (main app embeds widget extension)

## Platform Requirements

**Development:**
- macOS with Xcode 26.5
- Apple development team account (for signing)
- Entitlements provisioning profile with App Groups capability
- Physical device or widget simulator for widget preview/testing (widget interactivity not fully functional in iOS Simulator)

**Production:**
- iOS 26.5 or later
- App requires App Groups entitlement on device
- Home screen widget requires device with WidgetKit support (iOS 14+, but codebase targets 26.5)

---

*Stack analysis: 2026-07-17*
