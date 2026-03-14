import SwiftUI

/// Root navigation — shows LoginView until authenticated, then TabView with the main doctor workflows.
struct RootNavigationView: View {
    @Environment(SessionManager.self) private var session
    @Environment(AppState.self) private var appState

    var body: some View {
        Group {
            if session.isLoading && !session.isAuthenticated {
                splashView
            } else if !session.isAuthenticated {
                LoginView()
                    .transition(.opacity)
            } else {
                mainTabView
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.isAuthenticated)
    }

    // MARK: - Splash (during session restore)

    private var splashView: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "0E4D92"), Color(hex: "1976D2")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "stethoscope.circle.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(.white)
                Text("SehatSetu")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                ProgressView()
                    .tint(.white)
                    .padding(.top, 8)
            }
        }
    }

    // MARK: - Main Tab View

    private var mainTabView: some View {
        TabView(selection: Binding(
            get: { appState.selectedTab },
            set: { appState.selectedTab = $0 }
        )) {
            // Tab 1: Home
            HomeView()
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(0)

            // Tab 2: Records
            PatientRecordsView()
                .tabItem {
                    Label("Records", systemImage: "folder.fill")
                }
                .tag(1)

            // Tab 3: Activity
            ActivityView()
                .tabItem {
                    Label("Activity", systemImage: "bell.fill")
                }
                .badge(unreadBadge)
                .tag(2)

            // Tab 4: Profile
            ProfileView()
                .tabItem {
                    Label("Profile", systemImage: "person.circle.fill")
                }
                .tag(3)
        }
        .tint(Color(hex: "1976D2"))
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            Task { await SyncEngine.shared.triggerSync() }
        }
    }

    private var unreadBadge: Int {
        appState.unreadActivityCount
    }
}
