import SwiftUI

// MARK: - SSCard

struct SSCard<Content: View>: View {
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        content()
            .padding(16)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .shadow(color: .black.opacity(0.07), radius: 10, y: 3)
    }
}

#Preview("SSCard") {
    SSCard {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sample Card").font(.headline)
            Text("SSCard wraps any content with rounded bg + shadow.").font(.subheadline).foregroundStyle(.secondary)
        }
    }
    .padding()
}

