import SwiftUI

struct PatientLookupView: View {
    @State private var viewModel = PatientLookupViewModel()
    @State private var showScanner = false
    @State private var selectedPatient: Patient? = nil
    @State private var selectedRecordPatient: Patient? = nil
    @State private var selectedDraft: SourceConsultation? = nil
    @State private var pendingConsultationPatient: Patient? = nil
    @State private var pendingRecordPatient: Patient? = nil
    @State private var pendingDraftForReview: SourceConsultation? = nil
    @State private var pendingScanCandidate: PatientScanCandidate? = nil
    @State private var lastScanCandidate: PatientScanCandidate? = nil
    @State private var hasAppliedInitialCandidate = false
    @Environment(\.dismiss) private var dismiss

    let initialScanCandidate: PatientScanCandidate?

    init(initialScanCandidate: PatientScanCandidate? = nil) {
        self.initialScanCandidate = initialScanCandidate
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                    .padding()

                if let candidate = lastScanCandidate {
                    scanStatusCard(candidate)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                }

                if let errorMessage = viewModel.errorMessage {
                    errorBanner(message: errorMessage)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                }

                if viewModel.isLoading || viewModel.isLoadingPatientSummary {
                    ProgressView("Searching…")
                        .frame(maxHeight: .infinity)
                } else if !viewModel.searchQuery.isEmpty && viewModel.results.isEmpty {
                    emptySearchResults
                } else if viewModel.results.isEmpty {
                    idlePrompt
                } else {
                    patientList
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Find Patient")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showScanner = true
                    } label: {
                        Image(systemName: "qrcode.viewfinder")
                            .font(.title3)
                    }
                }
            }
            .onChange(of: viewModel.searchQuery) { _, _ in
                Task { await viewModel.search() }
            }
            .sheet(isPresented: $showScanner) {
                DataScannerView { candidate in
                    showScanner = false
                    lastScanCandidate = candidate
                    pendingScanCandidate = candidate
                } onManualEntry: {
                    showScanner = false
                }
            }
            .sheet(item: $pendingScanCandidate) { candidate in
                scanConfirmationSheet(candidate)
            }
            .sheet(
                item: Binding(
                    get: { viewModel.presentedPatientSummary },
                    set: { viewModel.presentedPatientSummary = $0 }
                ),
                onDismiss: handlePatientSummaryDismissal
            ) { summary in
                PatientSummarySheet(
                    summary: summary,
                    onStartConsultation: {
                        if let patient = viewModel.startConsultationFromSummary() {
                            pendingConsultationPatient = patient
                        }
                    },
                    onContinueReview: summary.hasPendingDraft ? {
                        if let draft = viewModel.continuePendingDraft() {
                            pendingDraftForReview = draft
                        }
                    } : nil,
                    onOpenFullRecord: {
                        pendingRecordPatient = summary.patient
                        viewModel.presentedPatientSummary = nil
                    }
                )
            }
            .fullScreenCover(item: $selectedPatient) { patient in
                ConsultationSessionView(patient: patient)
            }
            .fullScreenCover(item: $selectedRecordPatient) { patient in
                PatientRecordDetailView(patient: patient, showsCloseButton: true)
            }
            .sheet(item: $selectedDraft) { draft in
                DraftReviewView(sourceConsultationId: draft.id)
            }
        }
        .task {
            guard !hasAppliedInitialCandidate, let initialScanCandidate else { return }
            hasAppliedInitialCandidate = true
            lastScanCandidate = initialScanCandidate
            pendingScanCandidate = initialScanCandidate
        }
    }

    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Patient ID, phone, ABHA, or name…", text: $viewModel.searchQuery)
                .autocorrectionDisabled()
                .onSubmit { Task { await viewModel.search() } }
            if !viewModel.searchQuery.isEmpty {
                Button {
                    viewModel.searchQuery = ""
                    viewModel.results = []
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
    }

    private var patientList: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(viewModel.results) { patient in
                    PatientSummaryCard(patient: patient, compact: true)
                        .onTapGesture {
                            Task { await viewModel.selectPatient(patient) }
                        }
                        .padding(.horizontal)
                }
            }
            .padding(.vertical, 8)
        }
    }

    private var emptySearchResults: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.slash")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("No patients found")
                .font(.title3.bold())
            Text("Try scanning again or search by patient ID, phone number, internal ID, or ABHA number.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            SSButton(title: "Scan Patient Card", icon: "qrcode.viewfinder", style: .secondary) {
                showScanner = true
            }
            .frame(maxWidth: 220)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }

    private var idlePrompt: some View {
        VStack(spacing: 20) {
            Spacer()

            VStack(spacing: 10) {
                Image(systemName: "magnifyingglass.circle")
                    .font(.system(size: 52))
                    .foregroundStyle(Color(hex: "1976D2").opacity(0.8))
                Text("Find a Patient")
                    .font(.title3.bold())
                Text("Search by name, internal ID (SS-XXXX),\nphone number, or ABHA number.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 12) {
                tipRow(icon: "textformat.abc", text: "Type at least 2 characters to begin searching")
                tipRow(icon: "phone", text: "Include country code for phone search (+91…)")
                tipRow(icon: "qrcode", text: "Tap the QR icon in the toolbar to scan a patient card")
            }
            .padding(16)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal)

            SSButton(title: "Scan Patient Card", icon: "qrcode.viewfinder", style: .secondary) {
                showScanner = true
            }
            .frame(maxWidth: 220)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func tipRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color(hex: "1976D2"))
                .frame(width: 22)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    private func errorBanner(message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(message)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(.red)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.red.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func scanStatusCard(_ candidate: PatientScanCandidate) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "person.text.rectangle.fill")
                .font(.title3)
                .foregroundStyle(Color(hex: "1976D2"))

            VStack(alignment: .leading, spacing: 4) {
                Text("Detected patient identifier")
                    .font(.subheadline.bold())
                Text(candidate.normalizedValue)
                    .font(.headline.monospaced())
                Text("\(candidate.source.badgeLabel) · confirm before opening record")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(14)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }

    private func scanConfirmationSheet(_ candidate: PatientScanCandidate) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Capsule()
                .fill(Color.secondary.opacity(0.25))
                .frame(width: 42, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

            Text("Confirm patient ID")
                .font(.title3.bold())

            VStack(alignment: .leading, spacing: 10) {
                LabeledContent("Detected ID", value: candidate.normalizedValue)
                LabeledContent("Source", value: candidate.source.badgeLabel)
                LabeledContent("Confidence", value: "\(Int(candidate.confidence * 100))%")
            }
            .font(.subheadline)
            .padding(16)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 16))

            Text("Confirm the card match before opening the patient record.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            SSButton(title: "Confirm and Fetch Record", icon: "checkmark.circle.fill", style: .primary) {
                pendingScanCandidate = nil
                lastScanCandidate = candidate
                Task { await viewModel.lookupByScannedValue(candidate.normalizedValue) }
            }

            SSButton(title: "Rescan Card", icon: "qrcode.viewfinder", style: .secondary) {
                pendingScanCandidate = nil
                lastScanCandidate = nil
                showScanner = true
            }

            Button("Enter Manually") {
                pendingScanCandidate = nil
                lastScanCandidate = nil
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color(hex: "1976D2"))
            .frame(maxWidth: .infinity)

            Spacer()
        }
        .padding(.horizontal, 20)
        .presentationDetents([.medium])
    }

    private func handlePatientSummaryDismissal() {
        if let patient = pendingConsultationPatient {
            pendingConsultationPatient = nil
            DispatchQueue.main.async {
                selectedPatient = patient
            }
            return
        }

        if let patient = pendingRecordPatient {
            pendingRecordPatient = nil
            DispatchQueue.main.async {
                selectedRecordPatient = patient
            }
            return
        }

        if let draft = pendingDraftForReview {
            pendingDraftForReview = nil
            DispatchQueue.main.async {
                selectedDraft = draft
            }
        }
    }
}
