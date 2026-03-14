import SwiftUI

struct PatientSummarySheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: PatientReferenceViewModel

    let onStartConsultation: () -> Void
    let onContinueReview: (() -> Void)?
    let onOpenFullRecord: (() -> Void)?

    init(
        summary: PatientReferenceSummary,
        onStartConsultation: @escaping () -> Void,
        onContinueReview: (() -> Void)? = nil,
        onOpenFullRecord: (() -> Void)? = nil
    ) {
        self._viewModel = State(initialValue: PatientReferenceViewModel(summary: summary))
        self.onStartConsultation = onStartConsultation
        self.onContinueReview = onContinueReview
        self.onOpenFullRecord = onOpenFullRecord
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    PatientSummaryCard(patient: viewModel.summary.patient, compact: false)
                        .padding(.horizontal)

                    patientReferenceCard
                        .padding(.horizontal)

                    actionArea
                        .padding(.horizontal)
                }
                .padding(.vertical, 20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Patient Summary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var patientReferenceCard: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 16) {
                Label("Doctor Reference", systemImage: "stethoscope")
                    .font(.headline)

                if let latestEncounter = viewModel.summary.latestEncounter {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Latest Encounter")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        InfoRow(label: "Date", value: latestEncounter.encounteredAt.replacingOccurrences(of: "T", with: " ").prefix(19).description)
                        InfoRow(label: "Chief Complaint", value: latestEncounter.chiefComplaint ?? "Not recorded")
                    }
                }

                if let latestConsultation = viewModel.summary.latestConsultation {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Latest Consultation")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        InfoRow(label: "Status", value: latestConsultation.status.displayLabel)
                        InfoRow(label: "Complaint", value: latestConsultation.displayChiefComplaint ?? "Not captured")
                    }
                }

                if let pendingDraft = viewModel.summary.pendingDraft {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Pending Draft")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        InfoRow(label: "Ingestion", value: pendingDraft.ingestionStatus.displayLabel)
                        InfoRow(label: "Source Language", value: pendingDraft.sourceLanguage)
                    }
                }

                Text(viewModel.statusLine)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var actionArea: some View {
        VStack(spacing: 12) {
            if viewModel.summary.hasPendingDraft, let onContinueReview {
                SSButton(title: "Continue Review", icon: "doc.text.magnifyingglass", style: .secondary) {
                    onContinueReview()
                }
            }

            if let onOpenFullRecord {
                SSButton(title: "Open Full Record", icon: "folder.fill", style: .secondary) {
                    onOpenFullRecord()
                }
            }

            SSButton(title: "Start Consultation", icon: "stethoscope", style: .primary) {
                onStartConsultation()
            }
        }
    }
}
