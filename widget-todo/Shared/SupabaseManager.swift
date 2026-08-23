import Supabase
import Foundation

final class SupabaseManager {
    static let shared = SupabaseManager()

    let client: SupabaseClient

    private init() {
        client = SupabaseClient(
            supabaseURL: URL(string: "https://dssqawtbpvfdztrqvchj.supabase.co")!,
            supabaseKey: "sb_publishable_X4qE7RP5JCo161mIX4eTUA_VFN4CUb-"
        )
    }
}
