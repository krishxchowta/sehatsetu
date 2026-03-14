import Foundation
#if canImport(Supabase)
import Supabase
#endif

#if canImport(Supabase)
/// Singleton Supabase client. All modules access the database, auth, and realtime through this.
@MainActor
final class SupabaseManager {
    static let shared = SupabaseManager()

    // MARK: - Configuration
    // These are the same project values used by the web platform.
    // For production: move to Config.xcconfig and exclude from git.
    private let supabaseURL = URL(string: "https://apgulwxlilpkckgacsgt.supabase.co")!
    private let supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFwZ3Vsd3hsaWxwa2NrZ2Fjc2d0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzM0MDc0NTUsImV4cCI6MjA4ODk4MzQ1NX0.xhUTHrClf6bzsUitdODs4dYO4Zfk0sBsd32oAkqyC_0"

    let client: SupabaseClient

    private init() {
        client = SupabaseClient(
            supabaseURL: supabaseURL,
            supabaseKey: supabaseAnonKey,
            options: SupabaseClientOptions(
                auth: SupabaseClientOptions.AuthOptions(
                    // Emit the locally stored session immediately on launch without
                    // waiting for a network refresh. Avoids the deprecation warning
                    // about the old behavior in supabase-swift ≥ 2.x.
                    // Check session.isExpired if you need to enforce fresh tokens.
                    emitLocalSessionAsInitialSession: true
                )
            )
        )
    }

    // MARK: - Convenience accessors
    var auth: AuthClient { client.auth }
    var realtime: RealtimeClientV2 { client.realtimeV2 }

    // MARK: - Current user ID helper
    var currentUserId: UUID? {
        get async {
            try? await auth.session.user.id
        }
    }

    var currentAccessToken: String? {
        get async {
            do {
                let session = try await auth.session
                return session.accessToken
            } catch {
                return nil
            }
        }
    }
}
#else
/// Fallback stub to allow the project to compile when the Supabase package isn't available.
/// Any usage of this type will clearly indicate the missing dependency at runtime.
@MainActor
final class SupabaseManager {
    static let shared = SupabaseManager()
    private init() {}

    var auth: Never {
        fatalError("Supabase package is not integrated. Add the Supabase Swift package to resolve: https://github.com/supabase-community/supabase-swift")
    }
    var realtime: Never {
        fatalError("Supabase package is not integrated. Add the Supabase Swift package to resolve: https://github.com/supabase-community/supabase-swift")
    }

    var currentUserId: UUID? {
        get async {
            nil
        }
    }

    var currentAccessToken: String? {
        get async {
            nil
        }
    }
}
#endif
