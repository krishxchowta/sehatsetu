import SwiftUI

struct ConsultationReviewSection: View {
    let consultation: Consultation

    var body: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 14) {
                Label("Saved AI Draft", systemImage: "checklist")
                    .font(.headline)

                if let chiefComplaint = consultation.displayChiefComplaint, !chiefComplaint.isEmpty {
                    InfoRow(label: "Chief Complaint", value: chiefComplaint)
                }

                if !consultation.displaySymptoms.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Symptoms")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Text(consultation.displaySymptoms.joined(separator: ", "))
                            .font(.subheadline)
                    }
                }

                if let diagnosis = consultation.displayDiagnosis, !diagnosis.isEmpty {
                    InfoRow(label: "Diagnosis", value: diagnosis)
                }

                if !consultation.displayPrescription.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Prescription")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        ForEach(consultation.displayPrescription) { item in
                            Text("\(item.name ?? item.drugFallback) · \(item.dosage ?? "Dose pending") · \(item.frequency ?? "Frequency pending")")
                                .font(.subheadline)
                        }
                    }
                }

                if !consultation.displayDiagnosticTests.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Diagnostic Tests")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Text(consultation.displayDiagnosticTests.joined(separator: ", "))
                            .font(.subheadline)
                    }
                }

                if let followUp = consultation.displayFollowUpInstructions, !followUp.isEmpty {
                    InfoRow(label: "Follow-up", value: followUp)
                }

                if let notes = consultation.displayNotes, !notes.isEmpty {
                    InfoRow(label: "Doctor Notes", value: notes)
                }

                if let translatedPatientSpeech = consultation.displayTranslatedPatientSpeech, !translatedPatientSpeech.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Doctor-Side English Translation")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Text(translatedPatientSpeech)
                            .font(.subheadline)
                    }
                }

                if let originalLanguage = consultation.displayOriginalLanguage, !originalLanguage.isEmpty {
                    InfoRow(label: "Original Language", value: originalLanguage)
                }
            }
        }
    }
}
