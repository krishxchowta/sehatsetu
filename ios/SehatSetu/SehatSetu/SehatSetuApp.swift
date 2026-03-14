import SwiftUI

@main
struct SehatSetuApp: App {
    @State private var appState = AppState()
    @State private var sessionManager = SessionManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
                .environment(sessionManager)
                .task {
                    await sessionManager.restoreSession()
                }
        }
    }
}
