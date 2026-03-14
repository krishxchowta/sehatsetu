import SwiftUI

struct SSLanguageTag: View {
    let language: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "globe")
                .font(.system(size: 9))
            Text(language)
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(Color(hex: "1976D2"))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color(hex: "1976D2").opacity(0.1))
        .clipShape(Capsule())
    }
}
