import SwiftUI

struct ActivityView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel = ActivityViewModel()
    @State private var selectedEventId: UUID? = nil

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.events.isEmpty {
                    SSLoadingOverlay(message: "Loading activity…")
                } else if viewModel.events.isEmpty {
                    emptyState
                } else {
                    eventList
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Activity")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if viewModel.unreadCount > 0 {
                        Button("Mark All Read") {
                            if let userId = session.currentUser?.id {
                                Task { await viewModel.markAllRead(actorId: userId) }
                            }
                        }
                        .font(.subheadline)
                    }
                }
            }
            .refreshable {
                if let userId = session.currentUser?.id {
                    await viewModel.load(actorId: userId)
                }
            }
        }
        .task {
            if let userId = session.currentUser?.id {
                await viewModel.load(actorId: userId)
            }
        }
    }

    private var eventList: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(viewModel.events) { event in
                    ActivityEventRow(event: event)
                        .padding(.horizontal)
                }
            }
            .padding(.vertical, 8)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "bell.slash.fill")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("No activity yet")
                .font(.title3.bold())
            Text("Events like 'Draft Ready' and 'Approved' will appear here in real time.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(48)
    }
}

// MARK: - Activity Event Row

struct ActivityEventRow: View {
    let event: ActivityEvent

    var body: some View {
        HStack(spacing: 14) {
            // Icon
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.15))
                    .frame(width: 40, height: 40)
                Image(systemName: event.eventIcon)
                    .font(.subheadline)
                    .foregroundStyle(iconColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(event.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(event.isRead ? .primary : Color(hex: "1976D2"))
                if let desc = event.description {
                    Text(desc)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Text(event.createdAt.prefix(16).replacingOccurrences(of: "T", with: " "))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if !event.isRead {
                Circle()
                    .fill(Color(hex: "1976D2"))
                    .frame(width: 8, height: 8)
            }
        }
        .padding(14)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
    }

    private var iconColor: Color {
        switch event.eventColor {
        case "green": return .green
        case "red": return .red
        case "orange": return .orange
        default: return Color(hex: "1976D2")
        }
    }
}
