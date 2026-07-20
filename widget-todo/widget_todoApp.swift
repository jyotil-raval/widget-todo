import SwiftUI
import SwiftData

@main
struct widget_todoApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            MainTabView()
        }
        .modelContainer(SharedDataStore.shared.container)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                MigrationService.migrate(in: SharedDataStore.shared.container.mainContext)
            }
        }
    }
}

struct MainTabView: View {
    @Query private var allItems: [TodoItem]
    @State private var selectedTab = 0
    @AppStorage("completedTabLastViewedAt") private var lastViewedCompletedAt: Double = 0

    private var unseenCompletedCount: Int {
        let cutoff = Date(timeIntervalSince1970: lastViewedCompletedAt)
        return allItems.filter { $0.isCompleted && ($0.completedAt ?? .distantPast) > cutoff }.count
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayView()
                .tag(0)
                .tabItem { Label("Today", systemImage: "checklist") }

            TomorrowView()
                .tag(1)
                .tabItem { Label("Tomorrow", systemImage: "calendar.badge.clock") }

            SomedayView()
                .tag(2)
                .tabItem { Label("Someday", systemImage: "tray.full") }

            CompletedView()
                .badge(unseenCompletedCount)
                .tag(3)
                .tabItem { Label("Completed", systemImage: "checkmark.circle") }
        }
        .tint(Color.brass)
        .onOpenURL { url in
            switch url.host {
            case "today":     selectedTab = 0
            case "tomorrow":  selectedTab = 1
            case "someday":   selectedTab = 2
            case "completed": selectedTab = 3
            default: break
            }
        }
        .onChange(of: selectedTab) { _, newTab in
            if newTab == 3 {
                lastViewedCompletedAt = Date().timeIntervalSince1970
            }
        }
    }
}
