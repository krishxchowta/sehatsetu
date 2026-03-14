import SwiftUI

struct RecentPatientsSheet: View {
    let patients: [Patient]
    let onSelect: (Patient) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(patients) { patient in
                Button {
                    onSelect(patient)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Color(hex: "1976D2"))
                            .frame(width: 40, height: 40)
                            .overlay(
                                Text(patient.initials)
                                    .font(.caption.bold())
                                    .foregroundStyle(.white)
                            )

                        VStack(alignment: .leading, spacing: 4) {
                            Text(patient.fullName)
                                .font(.subheadline.bold())
                                .foregroundStyle(.primary)
                            Text(patient.displayId)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        SSLanguageTag(language: patient.preferredLanguage)
                    }
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("Recent Patients")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
