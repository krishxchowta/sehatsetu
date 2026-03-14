import Foundation
import Observation

#if canImport(Supabase)
import Supabase
#endif

/// Manages sign-in, sign-out, and session state.
#if canImport(Supabase)
@Observable
@MainActor
final class SessionManager {
    private let supabase = SupabaseManager.shared
    private let demoModeDefaultsKey = "sehatsetu.demoMode"

    var isLoading: Bool = false
    var isAuthenticated: Bool = false
    var currentUser: DoctorProfile? = nil
    var authError: String? = nil
    private(set) var isDemoSession: Bool = false

    // MARK: - Restore on launch

    func restoreSession() async {
        isLoading = true
        defer { isLoading = false }
        if UserDefaults.standard.bool(forKey: demoModeDefaultsKey) {
            currentUser = DoctorProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
                fullName: "Demo Doctor",
                role: "doctor_view",
                email: "demo@sehatsetu.local",
                department: "General Medicine"
            )
            isDemoSession = true
            isAuthenticated = true
            return
        }
        do {
            let session = try await supabase.auth.session
            await loadProfile(userId: session.user.id)
        } catch {
            isAuthenticated = false
        }
    }

    // MARK: - Sign In

    func signIn(email: String, password: String) async {
        isLoading = true
        authError = nil
        defer { isLoading = false }
        do {
            let session = try await supabase.auth.signIn(email: email, password: password)
            isDemoSession = false
            UserDefaults.standard.set(false, forKey: demoModeDefaultsKey)
            await loadProfile(userId: session.user.id)
        } catch {
            authError = error.localizedDescription
            isAuthenticated = false
        }
    }

    func signInWithDemoAccount() async {
        isLoading = true
        authError = nil
        defer { isLoading = false }

        try? await supabase.auth.signOut()

        currentUser = DoctorProfile(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            fullName: "Demo Doctor",
            role: "doctor_view",
            email: "demo@sehatsetu.local",
            department: "General Medicine"
        )
        isDemoSession = true
        UserDefaults.standard.set(true, forKey: demoModeDefaultsKey)
        isAuthenticated = true
        AuditLogger.log(action: "demo_sign_in", actorId: currentUser?.id.uuidString ?? "demo")
    }

    // MARK: - Sign Out

    func signOut() async {
        if !isDemoSession {
            try? await supabase.auth.signOut()
        }
        currentUser = nil
        isAuthenticated = false
        isDemoSession = false
        UserDefaults.standard.set(false, forKey: demoModeDefaultsKey)
        await RealtimeManager.shared.unsubscribeAll()
        OfflineQueueManager.shared.clearAll()
        AuditLogger.log(action: "sign_out", actorId: currentUser?.id.uuidString ?? "unknown")
    }

    // MARK: - Load profile + role check

    private func loadProfile(userId: UUID) async {
        do {
            let profile: DoctorProfile = try await supabase.client
                .from("profiles")
                .select("id, full_name, role")
                .eq("id", value: userId.uuidString)
                .single()
                .execute()
                .value

            let authEmail: String?
            do {
                let authSession = try await supabase.auth.session
                authEmail = authSession.user.email
            } catch {
                authEmail = nil
            }

            let resolvedProfile = DoctorProfile(
                id: profile.id,
                fullName: profile.fullName,
                role: profile.role,
                email: profile.email ?? authEmail,
                department: profile.department
            )

            // Only allow doctor-side roles
            let allowedRoles = ["admin", "doctor_view", "front_desk"]
            guard allowedRoles.contains(resolvedProfile.role) else {
                authError = "Access denied. This app is for clinical staff only."
                try? await supabase.auth.signOut()
                isAuthenticated = false
                return
            }

            currentUser = resolvedProfile
            isAuthenticated = true
            AuditLogger.log(action: "sign_in", actorId: userId.uuidString)

            // Start realtime subscriptions
            await RealtimeManager.shared.subscribeToActivityEvents(actorId: userId)
        } catch {
            authError = "Could not load profile: \(error.localizedDescription)"
            isAuthenticated = false
        }
    }
}
#else
@Observable
@MainActor
final class SessionManager {
    var isLoading: Bool = false
    var isAuthenticated: Bool = false
    var currentUser: DoctorProfile? = nil
    var authError: String? = nil
    private(set) var isDemoSession: Bool = false

    func restoreSession() async {
        if UserDefaults.standard.bool(forKey: "sehatsetu.demoMode") {
            currentUser = DoctorProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
                fullName: "Demo Doctor",
                role: "doctor_view",
                email: "demo@sehatsetu.local",
                department: "General Medicine"
            )
            isDemoSession = true
            isAuthenticated = true
            return
        }
        isAuthenticated = false
    }

    func signIn(email: String, password: String) async {
        isLoading = true
        defer { isLoading = false }
        authError = "Supabase SDK is not integrated. Add the Supabase Swift package to enable sign-in."
        isAuthenticated = false
    }

    func signInWithDemoAccount() async {
        isLoading = true
        authError = nil
        defer { isLoading = false }

        currentUser = DoctorProfile(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            fullName: "Demo Doctor",
            role: "doctor_view",
            email: "demo@sehatsetu.local",
            department: "General Medicine"
        )
        isDemoSession = true
        UserDefaults.standard.set(true, forKey: "sehatsetu.demoMode")
        isAuthenticated = true
    }

    func signOut() async {
        currentUser = nil
        isAuthenticated = false
        isDemoSession = false
        UserDefaults.standard.set(false, forKey: "sehatsetu.demoMode")
    }
}
#endif
