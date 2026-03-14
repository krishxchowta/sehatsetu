import SwiftUI

struct PatientQueueRow: View {
    let patient: Patient
    let subtitle: String?
    let onTap: () -> Void

    init(patient: Patient, subtitle: String? = nil, onTap: @escaping () -> Void) {
        self.patient = patient
        self.subtitle = subtitle
        self.onTap = onTap
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "1976D2"), Color(hex: "42A5F5")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 36, height: 36)
                        Text(patient.initials)
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(patient.fullName)
                            .font(.subheadline.bold())
                            .lineLimit(1)
                        Text(patient.displayId)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Divider()

                SSLanguageTag(language: patient.preferredLanguage)

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer()
            }
            .frame(width: 160, height: 150)
            .padding(14)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.07), radius: 8, y: 2)
        }
        .buttonStyle(.plain)
    }
}
