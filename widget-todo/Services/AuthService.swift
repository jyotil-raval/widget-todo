import Auth
import Combine
import Foundation
import PostgREST
import Supabase
import SwiftData

// Supabase dashboard requirement (not code): Auth → URL Configuration → Redirect URLs
// must include `widgettodo://login-callback`, or magic link emails will fail to redirect
// back into this app.

final class AuthService: ObservableObject {
    @Published var isAuthenticated = false
    @Published var currentUser: User?
    @Published var isSendingMagicLink = false
    @Published var magicLinkSent = false
    @Published var errorMessage: String?

    private var authStateTask: Task<Void, Never>?

    init() {
        Task { await refreshSession() }
        authStateTask = Task { [weak self] in
            for await (_, session) in SupabaseManager.shared.client.auth.authStateChanges {
                self?.isAuthenticated = session != nil
                self?.currentUser = session?.user
                if let self {
                    print("AuthService: isAuthenticated=\(self.isAuthenticated), user=\(String(describing: self.currentUser?.id))")
                }
                if session != nil {
                    do {
                        let result = try await SupabaseManager.shared.client
                            .from("todo_items")
                            .select("id")
                            .limit(1)
                            .execute()
                        // Log status/success only — the response body carries actual task rows
                        // (titles/notes), which shouldn't end up in console/crash logs.
                        print("SyncService: connection test status=\(result.status), success=true")
                    } catch {
                        print("SyncService: connection test error: \(error)")
                    }
                }
            }
        }
    }

    deinit {
        authStateTask?.cancel()
    }

    /// Checks for an already-persisted session on app launch — the Supabase SDK
    /// stores sessions in the Keychain and refreshes them automatically.
    func refreshSession() async {
        do {
            let session = try await SupabaseManager.shared.client.auth.session
            isAuthenticated = true
            currentUser = session.user
        } catch {
            isAuthenticated = false
            currentUser = nil
        }
        print("AuthService: isAuthenticated=\(isAuthenticated), user=\(String(describing: currentUser?.id))")
    }

    func sendMagicLink(email: String) async {
        isSendingMagicLink = true
        errorMessage = nil
        defer { isSendingMagicLink = false }

        do {
            try await SupabaseManager.shared.client.auth.signInWithOTP(
                email: email,
                redirectTo: URL(string: "widgettodo://login-callback")
            )
            magicLinkSent = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Completes the magic link sign-in from the `widgettodo://login-callback` deep link.
    /// `authStateChanges` above picks up the resulting session automatically.
    func handleAuthCallback(url: URL) async {
        do {
            _ = try await SupabaseManager.shared.client.auth.session(from: url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Signs out and immediately wipes the local store so the outgoing account's tasks
    /// don't linger on screen — or in the widget — before the next foreground sync would
    /// otherwise have caught the identity change (see `SyncService.sync`).
    func signOut() async {
        try? await SupabaseManager.shared.client.auth.signOut()
        SyncService.purgeLocalStore(context: SharedDataStore.shared.container.mainContext)
        SyncService.forgetSyncedIdentity()
    }
}
