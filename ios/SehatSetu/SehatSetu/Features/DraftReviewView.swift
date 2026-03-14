import SwiftUI

struct DraftReviewView: View {
    let sourceConsultationId: UUID?
    let consultationId: UUID?
    @State private var viewModel: DraftReviewViewModel
    @State private var approvalViewModel = ConsultationApprovalViewModel()
    @State private var realtime = RealtimeManager.shared

    init(sourceConsultationId: UUID?, consultationId: UUID? = nil) {
        self.sourceConsultationId = sourceConsultationId
        self.consultationId = consultationId
        self._viewModel = State(initialValue: DraftReviewViewModel(sourceConsultationId: sourceConsultationId, consultationId: consultationId))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if viewModel.isLoading {
                    SSLoadingOverlay(message: "Loading draft…")
                        .frame(height: 200)
                } else {
                    // Status card
                    processingStatusCard

                    // Raw transcript
                    if let sc = viewModel.sourceConsultation {
                        rawTranscriptSection(sc: sc)
                    }

                    // Generated sections (if completed)
                    if let consultation = viewModel.linkedConsultation {
                        doctorReviewEditor(consultation: consultation)
                            .padding(.horizontal)
                        ConsultationReviewSection(consultation: consultation)
                            .padding(.horizontal)
                        PatientAudioPlayerBar(viewModel: approvalViewModel)
                            .padding(.horizontal)
                    }

                    // Error
                    if let error = viewModel.errorMessage {
                        ErrorBanner(message: error)
                            .padding(.horizontal)
                    }

                    // Action buttons
                    actionButtons
                        .padding(.horizontal)
                        .padding(.bottom, 32)
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Draft Review")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await viewModel.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .task {
            await viewModel.load()
            await approvalViewModel.configure(with: viewModel.linkedConsultation)
        }
        .task {
            while !Task.isCancelled {
                if realtime.latestSourceConsultationChange != nil || realtime.latestConsultationChange != nil {
                    await viewModel.handleRealtimeChange()
                }
                if realtime.latestQueueChange != nil {
                    viewModel.routedQueues = inferredRoutedQueues()
                }
                try? await Task.sleep(nanoseconds: 1_200_000_000)
            }
        }
        .onChange(of: viewModel.linkedConsultation) { _, consultation in
            Task { await approvalViewModel.configure(with: consultation) }
        }
        .onChange(of: approvalViewModel.message) { _, message in
            guard message != nil else { return }
            viewModel.approvalMessage = message
            viewModel.routedQueues = approvalViewModel.routedQueues
            Task { await viewModel.refresh() }
        }
    }

    // MARK: - Processing Status

    private var processingStatusCard: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("Processing Status", systemImage: "gear.badge.checkmark")
                    .font(.headline)

                if let sc = viewModel.sourceConsultation {
                    HStack(spacing: 12) {
                        statusIcon(sc.ingestionStatus)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(sc.ingestionStatus.displayLabel)
                                .font(.subheadline.bold())
                            Text("Capture: \(sc.captureSource.replacingOccurrences(of: "_", with: " "))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(sc.updatedAt.prefix(19).replacingOccurrences(of: "T", with: " "))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        SSBadge(
                            label: sc.ingestionStatus.displayLabel,
                            color: badgeColor(sc.ingestionStatus)
                        )
                    }

                    if let errMsg = sc.errorMessage {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                            Text(errMsg)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                        .padding(10)
                        .background(Color.red.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }

                // Linked consultation status
                if let consultation = viewModel.linkedConsultation {
                    Divider()
                    HStack {
                        Label("Consultation Status", systemImage: "doc.badge.gearshape")
                            .font(.subheadline)
                        Spacer()
                        SSBadge(
                            label: consultation.status.displayLabel,
                            color: consultation.status == .approved ? .green : .orange
                        )
                    }
                }

                if let approvalMessage = viewModel.approvalMessage {
                    Divider()
                    Text(approvalMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if !viewModel.routedQueues.isEmpty {
                    HStack {
                        Label("Queued For", systemImage: "arrowshape.turn.up.right.fill")
                            .font(.subheadline)
                        Spacer()
                        Text(viewModel.routedQueues.joined(separator: ", "))
                            .font(.caption.bold())
                            .foregroundStyle(Color(hex: "1976D2"))
                    }
                }
            }
        }
        .padding(.horizontal)
    }

    private func statusIcon(_ status: SourceConsultation.IngestionStatus) -> some View {
        Group {
            switch status {
            case .received:
                Image(systemName: "tray.fill").foregroundStyle(.blue)
            case .processing:
                ProgressView().scaleEffect(0.8)
            case .completed:
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            case .failed:
                Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
            }
        }
        .font(.title3)
    }

    private func badgeColor(_ status: SourceConsultation.IngestionStatus) -> Color {
        switch status {
        case .received: return .blue
        case .processing: return .orange
        case .completed: return .green
        case .failed: return .red
        }
    }

    // MARK: - Raw Transcript

    private func rawTranscriptSection(sc: SourceConsultation) -> some View {
        SSCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Patient Conversation Transcript", systemImage: "text.quote")
                        .font(.headline)
                    Spacer()
                    SSLanguageTag(language: sc.sourceLanguage)
                }
                Text(sc.rawTranscript.isEmpty ? "(No transcript recorded)" : sc.rawTranscript)
                    .font(.subheadline)
                    .foregroundStyle(sc.rawTranscript.isEmpty ? .secondary : .primary)
                    .lineLimit(8)
            }
        }
        .padding(.horizontal)
    }

    private func doctorReviewEditor(consultation: Consultation) -> some View {
        SSCard {
            VStack(alignment: .leading, spacing: 14) {
                Label("Doctor Verification Workspace", systemImage: "square.and.pencil")
                    .font(.headline)

                Text("Review the multilingual draft, correct anything the model misunderstood, and approve only after it reflects the consultation accurately.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                VStack(spacing: 12) {
                    draftField("Chief Complaint", text: $viewModel.editor.chiefComplaint)
                    draftField("Diagnosis / Impression", text: $viewModel.editor.diagnosis)
                    draftField("Original Patient Language", text: $viewModel.editor.originalLanguage)
                    draftEditor("Symptoms (comma or new line separated)", text: $viewModel.editor.symptoms, minHeight: 76)
                    draftEditor("Doctor Notes", text: $viewModel.editor.notes, minHeight: 110)
                    draftEditor("Diagnostic Tests (one per line)", text: $viewModel.editor.diagnosticTests, minHeight: 90)
                    draftEditor("Prescription (drug | dosage | frequency | duration)", text: $viewModel.editor.prescription, minHeight: 110)
                    draftEditor("Follow-up Instructions", text: $viewModel.editor.followupInstructions, minHeight: 90)
                    draftEditor("English Doctor-Side Translation", text: $viewModel.editor.translatedPatientSpeech, minHeight: 120)
                }

                if consultation.status != .approved {
                    Text("The audio briefing below will read out the doctor-side English translation that accompanies this draft.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 12) {
            if viewModel.linkedConsultation != nil {
                SSButton(
                    title: "Save Doctor Edits",
                    icon: "square.and.arrow.down.fill",
                    style: .secondary,
                    isLoading: viewModel.isSavingEdits
                ) {
                    Task { _ = await viewModel.saveEdits() }
                }
            }

            // Approve (only when completed and not yet approved)
            if let consultation = viewModel.linkedConsultation,
               (viewModel.sourceConsultation?.ingestionStatus ?? .completed) == .completed,
               consultation.status == .draft || consultation.status == .underReview || consultation.status == .pendingApproval {
                SSButton(
                    title: "Approve Consultation",
                    icon: "checkmark.seal.fill",
                    style: .primary,
                    isLoading: approvalViewModel.isApproving
                ) {
                    Task {
                        if await approvalViewModel.approve(consultationId: consultation.id) {
                            viewModel.approvalMessage = approvalViewModel.message
                            viewModel.routedQueues = approvalViewModel.routedQueues
                            await viewModel.refresh()
                        }
                    }
                }
            }

            SSButton(
                title: "Refresh Status",
                icon: "arrow.clockwise",
                style: .secondary
            ) {
                Task { await viewModel.refresh() }
            }

            if let error = approvalViewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func inferredRoutedQueues() -> [String] {
        guard let latestQueueChange = realtime.latestQueueChange else {
            return []
        }

        var queues: [String] = []
        let keys = Set(latestQueueChange.keys)
        if keys.contains("drugs") {
            queues.append("pharmacy")
        }
        if keys.contains("tests") {
            queues.append("lab")
        }
        return queues
    }
}

private extension DraftReviewView {
    func draftField(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            TextField(title, text: text)
                .textInputAutocapitalization(.sentences)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    func draftEditor(_ title: String, text: Binding<String>, minHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            TextEditor(text: text)
                .frame(minHeight: minHeight)
                .padding(8)
                .scrollContentBackground(.hidden)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}
