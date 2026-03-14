import SwiftUI

/// Conventional SwiftUI root wrapper to make the app entry easy to find in Xcode.
struct ContentView: View {
    var body: some View {
        RootNavigationView()
    }
}

#Preview {
    ContentView()
        .environment(AppState())
        .environment(SessionManager())
}
