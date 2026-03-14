import SwiftUI

struct ConsultationSessionView: View {
    let patient: Patient
    @State private var viewModel: ConsultationSessionViewModel
    @State private var showPendingTranscriptionAlert = false
    @State private var showDebugPanel = true
    @Environment(\.dismiss) private var dismiss

    init(patient: Patient) {
        self.patient = patient
        self._viewModel = State(initialValue: ConsultationSessionViewModel(patient: patient))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Sync status banner (always at top)
                    SyncStatusBanner(status: viewModel.session.syncStatus)

                    // Patient summary
                    PatientSummaryCard(patient: patient, compact: false)
                        .padding(.horizontal)

                    // Secure backend processing
                    if viewModel.processingViewModel.stage != .idle {
                        ConsultationProcessingStatusView(viewModel: viewModel.processingViewModel)
                            .padding(.horizontal)
                    }

                    multilingualAssistantSection

                    // Language configuration
                    languageSection

                    // Audio capture
                    audioSection

                    // Transcript / notes
                    TranscriptEditorView(
                        transcript: $viewModel.session.rawTranscript,
                        notes: $viewModel.session.notes,
                        liveTranscript: viewModel.audioManager.liveTranscript
                    )
                    .padding(.horizontal)

                    // Error
                    if let error = viewModel.submitError {
                        ErrorBanner(message: error)
                            .padding(.horizontal)
                    }

                    debugSection

                    // Action buttons
                    actionButtons
                        .padding(.horizontal)
                        .padding(.bottom, 32)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("New Consultation")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Pending Transcripts", isPresented: $showPendingTranscriptionAlert) {
                Button("Submit Anyway", role: .destructive) {
                    Task { await viewModel.submitForProcessing() }
                }
                Button("Wait", role: .cancel) {}
            } message: {
                Text("There are \(viewModel.pendingSegmentsCount) audio segments still waiting for background transcription. Submitting now will use the current partial transcript. Would you like to wait for the network to stabilize?")
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save Draft") {
                        Task {
                            await viewModel.saveLocally()
                            dismiss()
                        }
                    }
                    .font(.subheadline)
                }
            }
        }
        .task { await viewModel.loadEncounters() }
        .navigationDestination(isPresented: $viewModel.didSubmitSuccessfully) {
            if let sourceId = viewModel.session.sourceConsultationId ?? viewModel.session.remoteSourceConsultationId {
                DraftReviewView(sourceConsultationId: sourceId, consultationId: viewModel.submittedConsultationId)
            } else if let consultationId = viewModel.submittedConsultationId {
                DraftReviewView(sourceConsultationId: nil, consultationId: consultationId)
            }
        }
    }

    // MARK: - Language

    private var multilingualAssistantSection: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 14) {
                Label("Multilingual Consultation Assistant", systemImage: "sparkles.rectangle.stack")
                    .font(.headline)

                Text("Patient speech is captured in the regional language, sent through Sarvam STT, Gemini clinical extraction, Google Neural TTS, and then stored through the secure SehatSetu backend and Supabase workflow.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 10) {
                    workflowPoint(icon: "waveform.and.mic", title: "1. Capture", detail: "Record the patient conversation. The patient can speak in Hindi, Tamil, Tulu, or other regional Indian languages.")
                    workflowPoint(icon: "text.bubble", title: "2. Draft", detail: "Speech is transcribed and translated into an English doctor-side draft with symptoms, tests, and medications.")
                    workflowPoint(icon: "checkmark.shield", title: "3. Verify", detail: "The doctor edits the summary, listens to the English audio briefing, and approves only after review.")
                }
            }
        }
        .padding(.horizontal)
    }

    private var languageSection: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("Consultation Languages", systemImage: "globe")
                    .font(.headline)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Patient Language")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Picker("", selection: $viewModel.session.sourceLanguage) {
                            ForEach(SupportedLanguages.all, id: \.self) { lang in
                                Text(lang).tag(lang)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Doctor Language")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Picker("", selection: $viewModel.session.doctorLanguage) {
                            ForEach(SupportedLanguages.all, id: \.self) { lang in
                                Text(lang).tag(lang)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Audio Section

    private var audioSection: some View {
        SSCard {
            VStack(spacing: 16) {
                HStack {
                    Label("Audio Capture", systemImage: "waveform.and.mic")
                        .font(.headline)
                    Spacer()
                    if viewModel.isProcessingCapturedSegment || viewModel.isRefreshingPendingSegments {
                        HStack(spacing: 6) {
                            ProgressView()
                                .scaleEffect(0.75)
                            Text(viewModel.pendingSegmentsCount > 1 
                                 ? "Syncing \(viewModel.pendingSegmentsCount) segments…" 
                                 : "Transcribing segment…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else if viewModel.pendingSegmentsCount > 0 {
                        HStack(spacing: 6) {
                            Image(systemName: "icloud.and.arrow.up")
                                .font(.caption)
                            Text("\(viewModel.pendingSegmentsCount) queued")
                                .font(.caption)
                        }
                        .foregroundStyle(.orange)
                    } else {
                        Text(viewModel.audioManager.elapsedFormatted)
                            .font(.system(.subheadline, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }

                // Waveform
                WaveformView(level: viewModel.audioManager.audioLevel,
                             isActive: viewModel.audioManager.recordingState == .recording)
                    .frame(height: 48)

                // Controls
                HStack(spacing: 20) {
                    Spacer()

                    switch viewModel.audioManager.recordingState {
                    case .idle, .stopped:
                        Button {
                            Task { await viewModel.startAudio() }
                        } label: {
                            Label("Record", systemImage: "mic.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(viewModel.isProcessingCapturedSegment
                                    ? Color.gray
                                    : Color(hex: "D32F2F"))
                                .clipShape(Capsule())
                        }
                        .disabled(viewModel.isProcessingCapturedSegment)

                    case .recording:
                        Button {
                            Task { await viewModel.pauseAudio() }
                        } label: {
                            Label("Pause", systemImage: "pause.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(Color(hex: "F57C00"))
                                .clipShape(Capsule())
                        }
                        .disabled(viewModel.isProcessingCapturedSegment)
                        Button {
                            Task { await viewModel.stopAudio() }
                        } label: {
                            Label("Stop", systemImage: "stop.fill")
                                .font(.subheadline.bold())
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(Color(.systemGray5))
                                .clipShape(Capsule())
                        }
                        .disabled(viewModel.isProcessingCapturedSegment)

                    case .paused:
                        Button {
                            Task { await viewModel.resumeAudio() }
                        } label: {
                            Label("Resume", systemImage: "play.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(Color(hex: "388E3C"))
                                .clipShape(Capsule())
                        }
                        .disabled(viewModel.isProcessingCapturedSegment)
                        Button {
                            Task { await viewModel.stopAudio() }
                        } label: {
                            Label("Stop", systemImage: "stop.fill")
                                .font(.subheadline.bold())
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(Color(.systemGray5))
                                .clipShape(Capsule())
                        }
                        .disabled(viewModel.isProcessingCapturedSegment)
                    }

                    Spacer()
                }
                // NOTE: .disabled() intentionally NOT applied to the HStack —
                // that would block ScrollView touch events during transcription.

                if let permErr = viewModel.audioManager.permissionError {
                    Text(permErr)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                }

                Text("Each audio segment is transcribed through Sarvam (with automatic Google fallback). Transcription will seamlessly resume in the background if the signal drops. Final submission processed via Gemini and neural TTS.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 12) {
            SSButton(
                title: "Submit for Processing",
                icon: "arrow.up.circle.fill",
                style: .primary,
                isLoading: viewModel.isSubmitting
            ) {
                if viewModel.pendingSegmentsCount > 0 {
                    showPendingTranscriptionAlert = true
                } else {
                    Task { await viewModel.submitForProcessing() }
                }
            }

            if viewModel.session.syncStatus == .failed {
                SSButton(
                    title: "Retry Sync",
                    icon: "arrow.triangle.2.circlepath",
                    style: .secondary
                ) {
                    Task { await viewModel.retrySync() }
                }
            }
        }
    }

    private var debugSection: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 14) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showDebugPanel.toggle()
                    }
                } label: {
                    HStack {
                        Label("Consultation Debug", systemImage: "ladybug.fill")
                            .font(.headline)
                        Spacer()
                        Image(systemName: showDebugPanel ? "chevron.up" : "chevron.down")
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)

                if showDebugPanel {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(viewModel.debugSnapshot, id: \.self) { line in
                            Text(line)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recent Events")
                            .font(.subheadline.bold())

                        if viewModel.debugEvents.isEmpty {
                            Text("No debug events captured yet.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(viewModel.debugEvents) { event in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(event.timestamp.formatted(date: .omitted, time: .standard))
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                    Text(event.message)
                                        .font(.caption.monospaced())
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(10)
                                .background(Color(.secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal)
    }
}

private extension ConsultationSessionView {
    func workflowPoint(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color(hex: "1976D2"))
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.bold())
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Error Banner

struct ErrorBanner: View {
    let message: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.caption)
        }
        .padding(12)
        .background(Color.orange.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
