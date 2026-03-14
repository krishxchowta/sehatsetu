import SwiftUI

struct PatientRecordDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var viewModel: PatientRecordDetailViewModel
    @State private var selectedSection: PatientRecordSection = .overview
    @State private var selectedPatientForConsultation: Patient? = nil
    @State private var showPrescriptionComposer = false
    @State private var selectedDraftForReview: SourceConsultation? = nil
    @State private var selectedConsultationDetail: Consultation? = nil

    let showsCloseButton: Bool

    init(patient: Patient, showsCloseButton: Bool = false) {
        self._viewModel = State(initialValue: PatientRecordDetailViewModel(patient: patient))
        self.showsCloseButton = showsCloseButton
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PatientSummaryCard(patient: viewModel.patientSummary, compact: false)

                actionBar

                sectionPicker

                if let errorMessage = viewModel.errorMessage {
                    errorBanner(errorMessage)
                }

                if let prescriptionMessage = viewModel.prescriptionMessage {
                    statusBanner(prescriptionMessage)
                }

                if viewModel.isLoading && viewModel.record == nil {
                    ProgressView("Loading patient record…")
                        .frame(maxWidth: .infinity, minHeight: 220)
                } else if let record = viewModel.record {
                    sectionContent(for: record)
                } else {
                    SSCard {
                        Text("No patient record is available yet.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Patient Record")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsCloseButton {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .task { await viewModel.load() }
        .refreshable { await viewModel.load() }
        .fullScreenCover(item: $selectedPatientForConsultation) { patient in
            ConsultationSessionView(patient: patient)
        }
        .sheet(isPresented: $showPrescriptionComposer) {
            PrescriptionComposerSheet(
                patients: [viewModel.patientSummary],
                initialPatient: viewModel.patientSummary,
                submitAction: { patient, items in
                    await viewModel.issuePrescription(medications: items)
                },
                statusMessage: viewModel.prescriptionMessage
            )
        }
        .sheet(item: $selectedDraftForReview) { draft in
            DraftReviewView(sourceConsultationId: draft.id)
        }
        .sheet(item: $selectedConsultationDetail) { consultation in
            consultationDetailSheet(consultation)
        }
    }

    private var actionBar: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 14) {
                Text("Doctor Actions")
                    .font(.headline)

                HStack(spacing: 10) {
                    SSButton(title: "Call Patient", icon: "phone.fill", style: .secondary) {
                        callPatient()
                    }
                    .disabled(viewModel.patientSummary.phone?.isEmpty != false)

                    SSButton(title: "Start Consultation", icon: "stethoscope", style: .primary) {
                        selectedPatientForConsultation = viewModel.patientSummary
                    }
                }

                SSButton(title: "Issue Prescription", icon: "pills.fill", style: .secondary) {
                    showPrescriptionComposer = true
                }

                if viewModel.patientSummary.phone?.isEmpty != false {
                    Text("No phone number is available for this patient.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var sectionPicker: some View {
        Picker("Section", selection: $selectedSection) {
            ForEach(PatientRecordSection.allCases) { section in
                Text(section.title).tag(section)
            }
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder
    private func sectionContent(for record: PatientRecordHistory) -> some View {
        switch selectedSection {
        case .overview:
            overviewSection(record)
        case .encounters:
            encountersSection(record)
        case .consultations:
            consultationsSection(record)
        case .medications:
            medicationsSection(record)
        case .history:
            historySection(record)
        }
    }

    private func overviewSection(_ record: PatientRecordHistory) -> some View {
        VStack(spacing: 16) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                overviewMetric(
                    title: "Latest Consultation",
                    value: record.latestConsultation?.displayChiefComplaint ?? record.latestConsultation?.displayDiagnosis ?? "No active consultation",
                    detail: record.latestConsultation.map { "Status: \($0.status.displayLabel)" } ?? "Awaiting next visit",
                    tint: Color(hex: "1976D2")
                )

                overviewMetric(
                    title: "Medication Actions",
                    value: "\(record.latestMedicationCount)",
                    detail: "Latest prescription items visible to pharmacy.",
                    tint: Color(hex: "2E7D32")
                )

                overviewMetric(
                    title: "Diagnostic Actions",
                    value: "\(record.latestDiagnosticCount)",
                    detail: "Latest recommended tests from the clinical record.",
                    tint: Color(hex: "E65100")
                )

                overviewMetric(
                    title: "Workflow Visibility",
                    value: record.latestConsultation?.status.displayLabel ?? "No record",
                    detail: record.workflowStatusText,
                    tint: Color(hex: "455A64")
                )
            }

            SSCard {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Latest Consultation Summary")
                        .font(.headline)

                    if let consultation = record.latestConsultation {
                        if !consultation.displaySymptoms.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Symptoms")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                FlowLayout(items: consultation.displaySymptoms)
                            }
                        }

                        InfoRow(label: "Impression", value: consultation.displayDiagnosis ?? "Pending doctor review")
                        InfoRow(label: "Notes", value: consultation.displayNotes ?? "No notes recorded")
                    } else {
                        Text("No recent consultation notes found.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func encountersSection(_ record: PatientRecordHistory) -> some View {
        recordListCard(title: "Visit History", emptyText: "No encounters found.") {
            ForEach(record.encounters) { encounter in
                recordRow(
                    title: encounter.chiefComplaint ?? "Encounter",
                    subtitle: encounter.createdAt.prefix(19).description,
                    badge: encounter.status.capitalized
                )
            }
        }
    }

    private func consultationsSection(_ record: PatientRecordHistory) -> some View {
        recordListCard(title: "Clinical Notes", emptyText: "No consultations recorded.") {
            ForEach(record.consultations) { consultation in
                VStack(alignment: .leading, spacing: 10) {
                    recordRow(
                        title: consultation.displayDiagnosis ?? consultation.displayChiefComplaint ?? "Consultation draft recorded",
                        subtitle: consultation.createdAt.prefix(19).description,
                        badge: consultation.status.displayLabel
                    )

                    Text(consultation.displayNotes ?? "Draft awaiting review…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    HStack {
                        Spacer()
                        Button(consultation.sourceConsultationId == nil ? "Open Record" : "Open Draft") {
                            openConsultation(consultation)
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color(hex: "1976D2"))
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func medicationsSection(_ record: PatientRecordHistory) -> some View {
        recordListCard(title: "Medication History", emptyText: "No prescriptions found.") {
            ForEach(record.prescriptions) { prescription in
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Prescription #\(prescription.id.uuidString.prefix(8))")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(prescription.createdAt.prefix(10))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    ForEach(prescription.prescriptionItems) { item in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.medicationName)
                                    .font(.subheadline.bold())
                                Text([item.dosage, item.frequency, item.duration].compactMap { $0 }.joined(separator: " • "))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if let instructions = item.instructions, !instructions.isEmpty {
                                    Text("“\(instructions)”")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            SSBadge(label: item.status.capitalized, color: .blue)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func historySection(_ record: PatientRecordHistory) -> some View {
        recordListCard(title: "Clinical Care Journey", emptyText: "No history events found.") {
            ForEach(record.timelineEvents) { event in
                VStack(alignment: .leading, spacing: 6) {
                    Text(event.eventType.replacingOccurrences(of: "_", with: " ").capitalized)
                        .font(.subheadline.bold())
                    Text(event.occurredAt.prefix(19).description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(event.metadataSummary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func overviewMetric(title: String, value: String, detail: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(tint)
            Text(value)
                .font(.headline)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        .padding(16)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func recordListCard<Content: View>(title: String, emptyText: String, @ViewBuilder content: @escaping () -> Content) -> some View {
        SSCard {
            VStack(alignment: .leading, spacing: 14) {
                Text(title)
                    .font(.headline)

                if let record = viewModel.record,
                   ((title == "Visit History" && record.encounters.isEmpty)
                    || (title == "Clinical Notes" && record.consultations.isEmpty)
                    || (title == "Medication History" && record.prescriptions.isEmpty)
                    || (title == "Clinical Care Journey" && record.timelineEvents.isEmpty)) {
                    Text(emptyText)
                        .foregroundStyle(.secondary)
                } else {
                    content()
                }
            }
        }
    }

    private func recordRow(title: String, subtitle: String, badge: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.bold())
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            SSBadge(label: badge, color: .blue)
        }
    }

    private func errorBanner(_ text: String) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.red.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func statusBanner(_ text: String) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(text.lowercased().contains("could not") ? .red : .green)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background((text.lowercased().contains("could not") ? Color.red : Color.green).opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func callPatient() {
        guard let phone = viewModel.patientSummary.phone?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !phone.isEmpty,
              let url = URL(string: "tel://\(phone.replacingOccurrences(of: " ", with: ""))") else {
            return
        }
        openURL(url)
    }

    private func openConsultation(_ consultation: Consultation) {
        if let sourceConsultationId = consultation.sourceConsultationId {
            selectedDraftForReview = SourceConsultation(
                id: sourceConsultationId,
                patientId: consultation.patientId,
                encounterId: consultation.encounterId,
                doctorId: nil,
                sourceLanguage: consultation.displayOriginalLanguage ?? viewModel.patientSummary.preferredLanguage,
                doctorLanguage: consultation.consultationLanguage,
                detectedLanguage: consultation.displayOriginalLanguage,
                rawTranscript: consultation.displayNotes ?? "",
                translatedTranscript: consultation.displayTranslatedPatientSpeech,
                ingestionStatus: .completed,
                captureSource: "consultation",
                audioStoragePath: nil,
                linkedConsultationId: consultation.id,
                errorMessage: nil,
                createdAt: consultation.createdAt,
                updatedAt: consultation.createdAt
            )
        } else {
            selectedConsultationDetail = consultation
        }
    }

    private func consultationDetailSheet(_ consultation: Consultation) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    InfoRow(label: "Status", value: consultation.status.displayLabel)
                    InfoRow(label: "Chief Complaint", value: consultation.displayChiefComplaint ?? "Not captured")
                    InfoRow(label: "Diagnosis", value: consultation.displayDiagnosis ?? "Pending")
                    InfoRow(label: "Notes", value: consultation.displayNotes ?? "No notes recorded")

                    if !consultation.displaySymptoms.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Symptoms")
                                .font(.headline)
                            FlowLayout(items: consultation.displaySymptoms)
                        }
                    }

                    if !consultation.displayPrescription.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Prescription")
                                .font(.headline)
                            ForEach(consultation.displayPrescription) { item in
                                Text([item.drugFallback, item.dosage, item.frequency, item.duration].compactMap { $0 }.joined(separator: " • "))
                                    .font(.subheadline)
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Consultation Record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        selectedConsultationDetail = nil
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct FlowLayout: View {
    let items: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray6))
                    .clipShape(Capsule())
            }
        }
    }
}
