import SwiftUI

struct ProfileView: View {
    @Environment(SessionManager.self) private var session
    @State private var showSignOutConfirm = false

    var body: some View {
        NavigationStack {
            List {
                // Doctor info section
                Section {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(LinearGradient(
                                    colors: [Color(hex: "0E4D92"), Color(hex: "42A5F5")],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                ))
                                .frame(width: 56, height: 56)
                            Text(initials)
                                .font(.title3.bold())
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Dr. \(session.currentUser?.fullName ?? "—")")
                                .font(.headline)
                            Text(session.currentUser?.role.replacingOccurrences(of: "_", with: " ").capitalized ?? "—")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if let dept = session.currentUser?.department {
                                Text(dept)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                // Sync status
                Section("Sync Queue") {
                    let queue = OfflineQueueManager.shared
                    LabeledContent("Pending uploads", value: "\(queue.pendingCount)")
                    LabeledContent("Currently syncing", value: "\(queue.syncingCount)")
                    if queue.pendingCount > 0 {
                        Button("Sync Now") {
                            Task { await SyncEngine.shared.triggerSync() }
                        }
                        .foregroundStyle(Color(hex: "1976D2"))
                    }
                }

                // Connectivity
                Section("Network") {
                    let network = NetworkMonitor.shared
                    HStack {
                        Text("Status")
                        Spacer()
                        SSBadge(
                            label: network.isConnected ? "Online" : "Offline",
                            color: network.isConnected ? .green : .red
                        )
                    }
                    switch network.connectionType {
                    case .wifi:
                        LabeledContent("Connection", value: "Wi-Fi")
                    case .cellular:
                        LabeledContent("Connection", value: "Cellular")
                    default:
                        LabeledContent("Connection", value: "Unknown")
                    }
                }

                // App info
                Section("About") {
                    LabeledContent("Version", value: "SehatSetu v1.0 (Phase 6)")
                    LabeledContent("Platform", value: "iOS Doctor Capture Client")
                    LabeledContent("Backend", value: "Supabase (shared with web)")
                }

                // Sign out
                Section {
                    Button(role: .destructive) {
                        showSignOutConfirm = true
                    } label: {
                        Label("Sign Out", systemImage: "arrow.right.square.fill")
                    }
                }
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.large)
            .confirmationDialog("Sign out of SehatSetu?", isPresented: $showSignOutConfirm, titleVisibility: .visible) {
                Button("Sign Out", role: .destructive) {
                    Task { await session.signOut() }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private var initials: String {
        let name = session.currentUser?.fullName ?? "D"
        return name.split(separator: " ").prefix(2)
            .map { String($0.prefix(1)).uppercased() }
            .joined()
    }
}
