import SwiftUI

// MARK: - Sync Status Banner

struct SyncStatusBanner: View {
    let status: SyncStatus

    var body: some View {
        HStack(spacing: 10) {
            if status == .syncing {
                ProgressView()
                    .scaleEffect(0.75)
                    .tint(foregroundColor)
            } else {
                Image(systemName: status.icon)
                    .font(.subheadline)
                    .foregroundStyle(foregroundColor)
            }
            Text(status.displayLabel)
                .font(.subheadline.bold())
                .foregroundStyle(foregroundColor)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
        .animation(.easeInOut, value: status)
    }

    private var backgroundColor: Color {
        switch status {
        case .local:    return Color.yellow.opacity(0.12)
        case .syncing:  return Color(hex: "1976D2").opacity(0.10)
        case .synced:   return Color.green.opacity(0.12)
        case .failed:   return Color.red.opacity(0.10)
        }
    }

    private var foregroundColor: Color {
        switch status {
        case .local:    return .orange
        case .syncing:  return Color(hex: "1976D2")
        case .synced:   return .green
        case .failed:   return .red
        }
    }
}

#Preview("SyncStatusBanner") {
    VStack(spacing: 12) {
        SyncStatusBanner(status: .local)
        SyncStatusBanner(status: .syncing)
        SyncStatusBanner(status: .synced)
        SyncStatusBanner(status: .failed)
    }
    .padding()
    .background(Color(.systemGroupedBackground))
}
