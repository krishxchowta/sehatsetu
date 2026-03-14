import SwiftUI

struct SSBadge: View {
    let label: String
    var color: Color = Color(hex: "1976D2")

    var body: some View {
        Text(label)
            .font(.caption.bold())
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.12))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}
