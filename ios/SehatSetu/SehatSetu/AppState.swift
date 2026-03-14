import Foundation
import SwiftUI
import Observation

/// Global observable app state — injected via .environment() at the top of the hierarchy.
@Observable
@MainActor
final class AppState {
    // Auth
    var isAuthenticated: Bool = false
    var currentUserId: String? = nil
    var currentUserName: String = ""
    var currentUserRole: String = ""
    var currentUserEmail: String = ""

    // Connectivity
    var isOnline: Bool = true

    // Sync queue depth
    var pendingSyncCount: Int = 0

    // Unread activity events
    var unreadActivityCount: Int = 0

    // Navigation
    var selectedTab: Int = 0
    var navigationPath = NavigationPath()

    func resetAuth() {
        isAuthenticated = false
        currentUserId = nil
        currentUserName = ""
        currentUserRole = ""
        currentUserEmail = ""
        pendingSyncCount = 0
        unreadActivityCount = 0
        selectedTab = 0
    }
}
