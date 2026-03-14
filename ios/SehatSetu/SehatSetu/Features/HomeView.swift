import SwiftUI

struct HomeView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel = HomeViewModel()
    @State private var showPatientLookup = false
    @State private var showScanner = false
    @State private var showPrescriptionComposer = false
    @State private var initialScanCandidate: PatientScanCandidate? = nil
    @State private var selectedDraft: SourceConsultation? = nil
    @State private var selectedPatient: Patient? = nil

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    headerSection

                    // Quick Actions
                    quickActionsGrid
                        .padding(.horizontal)

                    // Pending Drafts
                    if !viewModel.pendingDrafts.isEmpty {
                        pendingDraftsSection
                    }

                    if viewModel.pendingDrafts.isEmpty && !viewModel.isLoading {
                        emptyState
                    }
                }
                .padding(.bottom, 32)
            }
            .background(Color(.systemGroupedBackground))
            .refreshable { await viewModel.loadTodayData() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .sheet(isPresented: $showPatientLookup, onDismiss: {
                initialScanCandidate = nil
            }) {
                PatientLookupView(initialScanCandidate: initialScanCandidate)
            }
            .sheet(isPresented: $showScanner) {
                DataScannerView(onResult: { candidate in
                    showScanner = false
                    initialScanCandidate = candidate
                    showPatientLookup = true
                }, onManualEntry: {
                    showScanner = false
                    initialScanCandidate = nil
                    showPatientLookup = true
                })
            }
            .sheet(isPresented: $showPrescriptionComposer) {
                PrescriptionComposerSheet(
                    patients: viewModel.recentPatients,
                    initialPatient: nil,
                    submitAction: { patient, items in
                        await viewModel.issuePrescription(for: patient, medications: items)
                    },
                    statusMessage: viewModel.prescriptionMessage
                )
            }
            .sheet(item: $selectedDraft) { draft in
                DraftReviewView(sourceConsultationId: draft.id)
            }
            .fullScreenCover(item: $selectedPatient) { patient in
                ConsultationSessionView(patient: patient)
            }
        }
        .task { await viewModel.loadTodayData() }
    }

    // MARK: - Subviews

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(greeting + ",")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Dr. \(session.currentUser?.fullName ?? "Doctor")")
                .font(.title.bold())
            Text(Date().formatted(date: .long, time: .omitted))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
        .padding(.top, 8)
    }

    private var quickActionsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            QuickActionCard(
                title: "Start Consultation",
                subtitle: "Search & begin",
                icon: "plus.circle.fill",
                color: Color(hex: "1976D2")
            ) {
                initialScanCandidate = nil
                showPatientLookup = true
            }

            QuickActionCard(
                title: "Scan Patient ID",
                subtitle: "QR / Barcode",
                icon: "qrcode.viewfinder",
                color: Color(hex: "388E3C")
            ) { showScanner = true }

            QuickActionCard(
                title: "Pending Drafts",
                subtitle: "\(viewModel.pendingDrafts.count) awaiting",
                icon: "doc.text.fill",
                color: Color(hex: "E65100")
            ) {
                if let firstDraft = viewModel.pendingDrafts.first {
                    selectedDraft = firstDraft
                }
            }

            QuickActionCard(
                title: "Issue Prescription",
                subtitle: "Send to pharmacy",
                icon: "pills.fill",
                color: Color(hex: "1565C0")
            ) {
                showPrescriptionComposer = true
            }
        }
    }



    private var pendingDraftsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Pending Drafts", count: viewModel.pendingDrafts.count)
                .padding(.horizontal)

            VStack(spacing: 8) {
                ForEach(viewModel.pendingDrafts) { draft in
                    PendingDraftRow(draft: draft)
                        .padding(.horizontal)
                        .onTapGesture { selectedDraft = draft }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar.badge.plus")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("No activity today")
                .font(.title3.bold())
            Text("Tap 'Start Consultation' to begin\nrecording a new patient session.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            SSButton(title: "Start Consultation", icon: "plus", style: .primary) {
                initialScanCandidate = nil
                showPatientLookup = true
            }
            .frame(maxWidth: 240)
            SSButton(title: "Issue Prescription", icon: "pills.fill", style: .secondary) {
                showPrescriptionComposer = true
            }
            .frame(maxWidth: 240)
        }
        .frame(maxWidth: .infinity)
        .padding(48)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            HStack(spacing: 6) {
                Image(systemName: "stethoscope.circle.fill")
                    .foregroundStyle(Color(hex: "1976D2"))
                Text("SehatSetu")
                    .font(.headline)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            if viewModel.isLoading {
                ProgressView().scaleEffect(0.8)
            }
        }
    }
}

// MARK: - Quick Action Card

struct QuickActionCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                Spacer()
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
            .padding(16)
            .background(.background)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Section Header

struct SectionHeader: View {
    let title: String
    let count: Int

    var body: some View {
        HStack {
            Text(title)
                .font(.headline)
            Spacer()
            Text("\(count)")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color(hex: "1976D2").opacity(0.15))
                .foregroundStyle(Color(hex: "1976D2"))
                .clipShape(Capsule())
        }
    }
}

// MARK: - Pending Draft Row

struct PendingDraftRow: View {
    let draft: SourceConsultation

    private var statusColor: Color {
        switch draft.ingestionStatus {
        case .received:
            return .blue
        case .processing:
            return .orange
        case .completed:
            return .green
        case .failed:
            return .red
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.text.fill")
                .font(.title3)
                .foregroundStyle(Color(hex: "E65100"))
                .frame(width: 36)

            VStack(alignment: .leading, spacing: 3) {
                Text(draft.sourceLanguage + " → " + draft.doctorLanguage)
                    .font(.subheadline.bold())
                HStack {
                    SSBadge(
                        label: draft.ingestionStatus.displayLabel,
                        color: statusColor
                    )
                    Text(draft.createdAt.prefix(10))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
    }
}
