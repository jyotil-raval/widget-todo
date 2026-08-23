import SwiftUI
import SwiftData

@main
struct widget_todoApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var authService = AuthService()

    var body: some Scene {
        WindowGroup {
            Group {
                if authService.isAuthenticated {
                    MainTabView()
                } else {
                    AuthView()
                }
            }
            .environmentObject(authService)
            .onOpenURL { url in
                guard url.scheme == "widgettodo", url.host == "login-callback" else { return }
                Task { await authService.handleAuthCallback(url: url) }
            }
        }
        .modelContainer(SharedDataStore.shared.container)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                let context = SharedDataStore.shared.container.mainContext
                MigrationService.migrate(in: context)
                Task {
                    await SyncService.sync(context: context)
                }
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
                .tabItem { Label("Today", systemImage: "sun.max") }

            TomorrowView()
                .tag(1)
                .tabItem { Label("Tomorrow", systemImage: "moon") }

            SomedayView()
                .tag(2)
                .tabItem { Label("Someday", systemImage: "tray") }

            CompletedView()
                .badge(unseenCompletedCount)
                .tag(3)
                .tabItem { Label("Done", systemImage: "checkmark") }
        }
        .tint(Color.accent)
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
