import SwiftUI

struct PatientSummaryCard: View {
    let patient: Patient
    var compact: Bool = false

    var body: some View {
        if compact {
            compactCard
        } else {
            fullCard
        }
    }

    // MARK: - Compact (used in search results list)
    private var compactCard: some View {
        HStack(spacing: 14) {
            // Avatar
            ZStack {
                Circle()
                    .fill(LinearGradient(
                        colors: [Color(hex: "1976D2"), Color(hex: "42A5F5")],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                    .frame(width: 44, height: 44)
                Text(patient.initials)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(patient.fullName)
                    .font(.subheadline.bold())
                HStack(spacing: 8) {
                    Text(patient.displayId)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let phone = patient.phone {
                        Text("· \(phone)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                SSLanguageTag(language: patient.preferredLanguage)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
    }

    // MARK: - Full (used in consultation start screen)
    private var fullCard: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 16) {
                // Header row
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(
                                colors: [Color(hex: "1976D2"), Color(hex: "42A5F5")],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            ))
                            .frame(width: 56, height: 56)
                        Text(patient.initials)
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(patient.fullName)
                            .font(.title3.bold())
                        Text(patient.displayId)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    SSBadge(label: patient.gender ?? "—", color: .blue)
                }

                Divider()

                // Info grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    InfoRow(label: "Phone", value: patient.phone ?? "—")
                    InfoRow(label: "DOB", value: patient.dateOfBirth ?? "—")
                    InfoRow(label: "Preferred Language", value: patient.preferredLanguage)
                    if let abha = patient.abhaId {
                        InfoRow(label: "ABHA", value: abha)
                    }
                    if let caregiver = patient.caregiverName {
                        InfoRow(label: "Caregiver", value: caregiver)
                    }
                }
            }
        }
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.bold())
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
