import SwiftUI

// MARK: - SSButton

enum SSButtonStyle {
    case primary, secondary, destructive
}

struct SSButton: View {
    let title: String
    var icon: String? = nil
    var style: SSButtonStyle = .primary
    var isLoading: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: { if !isLoading { action() } }) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .scaleEffect(0.85)
                        .tint(textColor)
                } else if let icon = icon {
                    Image(systemName: icon)
                        .font(.subheadline.weight(.semibold))
                }
                Text(title)
                    .font(.subheadline.bold())
            }
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .opacity(isLoading ? 0.8 : 1.0)
        }
        .buttonStyle(.plain)
    }

    private var textColor: Color {
        switch style {
        case .primary: return .white
        case .secondary: return Color(hex: "1976D2")
        case .destructive: return .white
        }
    }

    private var background: some View {
        Group {
            switch style {
            case .primary:
                LinearGradient(
                    colors: [Color(hex: "1565C0"), Color(hex: "1976D2")],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .secondary:
                Color(hex: "1976D2").opacity(0.12)
            case .destructive:
                LinearGradient(
                    colors: [Color(hex: "B71C1C"), Color(hex: "D32F2F")],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            }
        }
    }
}

#Preview("SSButton") {
    VStack(spacing: 12) {
        SSButton(title: "Submit for Processing", icon: "arrow.up.circle.fill", style: .primary) {}
        SSButton(title: "Save Draft", icon: "square.and.arrow.down", style: .secondary) {}
        SSButton(title: "Delete", icon: "trash", style: .destructive) {}
        SSButton(title: "Loading…", style: .primary, isLoading: true) {}
    }
    .padding()
}
