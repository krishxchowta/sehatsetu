import Foundation
import Observation

#if canImport(Supabase)
import Supabase
#endif

#if canImport(Supabase)
@Observable
@MainActor
final class ConsultationSessionViewModel {
    struct DebugEvent: Identifiable, Hashable {
        let id = UUID()
        let timestamp: Date
        let message: String
    }

    private let supabase = SupabaseManager.shared
    private let offlineQueue = OfflineQueueManager.shared
    private let syncEngine = SyncEngine.shared
    private let network = NetworkMonitor.shared
    private let attachmentStore = ConsultationAttachmentStore.shared
    private let pipelineService = ConsultationPipelineService.shared
    private let audioUploadService = AudioUploadService.shared

    var session: ConsultationSession
    var audioManager = AudioCaptureManager()
    var processingViewModel = ConsultationProcessingViewModel()
    var isSubmitting = false
    var isProcessingCapturedSegment = false
    var submitError: String? = nil
    var didSubmitSuccessfully = false
    var submittedConsultationId: UUID? = nil

    // Active encounter linking
    var availableEncounters: [Encounter] = []
    var selectedEncounterId: UUID? = nil
    private var segmentFilePaths: [String] = []
    private var pendingSegmentTranscriptionPaths: [String] = []
    var pendingSegmentsCount: Int { pendingSegmentTranscriptionPaths.count }
    private var nextSegmentIndex = 0
    private var segmentRetryTask: Task<Void, Never>? = nil
    private let segmentRetryDelayNanoseconds: UInt64 = 6_000_000_000
    private(set) var isRefreshingPendingSegments = false
    private(set) var debugEvents: [DebugEvent] = []

    init(patient: Patient) {
        self.session = ConsultationSession(
            patientId: patient.id,
            patientName: patient.fullName,
            patientInternalId: patient.internalPatientId,
            encounterId: UUID() // placeholder; set from availableEncounters
        )
        logDebug("Consultation opened for patient \(patient.fullName) (\(patient.displayId))")
    }

    // MARK: - Load or create encounter

    func loadEncounters() async {
        logDebug("Loading recent encounters for patient \(session.patientId.uuidString)")
        do {
            let encounters: [Encounter] = try await supabase.client
                .from("encounters")
                .select()
                .eq("patient_id", value: session.patientId.uuidString)
                .order("created_at", ascending: false)
                .limit(5)
                .execute()
                .value
            availableEncounters = encounters
            // Auto-select most recent
            if let first = encounters.first {
                selectedEncounterId = first.id
                session.encounterId = first.id
            }
            logDebug("Loaded \(encounters.count) encounter(s); selected encounter \(selectedEncounterId?.uuidString ?? "none")")
        } catch {
            logDebug("Encounter load failed: \(error.localizedDescription)")
            print("[ConsultationVM] Encounters load error: \(error)")
        }
    }

    // MARK: - Audio control

    func startAudio() async {
        submitError = nil
        logDebug("Start audio tapped; language=\(session.sourceLanguage)")
        let permissionsGranted = await audioManager.requestPermissions(consultationLanguage: session.sourceLanguage)
        guard permissionsGranted else {
            logDebug("Audio permission denied: \(audioManager.permissionError ?? "unknown permission error")")
            return
        }
        do {
            let outputURL = try attachmentStore.makeRecordingSegmentURL(for: session.id, segmentIndex: nextSegmentIndex)
            try audioManager.startRecording(outputURL: outputURL)
            logDebug("Recording started at segment \(nextSegmentIndex) -> \(outputURL.lastPathComponent)")
        } catch {
            submitError = "Could not start audio capture: \(error.localizedDescription)"
            logDebug("Audio start failed: \(error.localizedDescription)")
            print("[ConsultationVM] Audio start error: \(error)")
        }
    }

    func pauseAudio() async {
        guard audioManager.recordingState == .recording else { return }
        logDebug("Pause tapped at elapsed \(audioManager.elapsedFormatted)")
        audioManager.pauseRecording()
        await finalizeCurrentSegment(keepPausedState: true)
    }

    func resumeAudio() async {
        guard audioManager.recordingState == .paused else { return }
        submitError = nil
        logDebug("Resume tapped; next segment index \(nextSegmentIndex)")
        do {
            let outputURL = try attachmentStore.makeRecordingSegmentURL(for: session.id, segmentIndex: nextSegmentIndex)
            try audioManager.resumeRecording(outputURL: outputURL)
            logDebug("Recording resumed into \(outputURL.lastPathComponent)")
        } catch {
            submitError = "Could not resume audio capture: \(error.localizedDescription)"
            logDebug("Resume failed: \(error.localizedDescription)")
        }
    }

    func stopAudio() async {
        guard audioManager.recordingState == .recording || audioManager.recordingState == .paused else { return }
        logDebug("Stop tapped; state=\(recordingStateLabel)")
        if audioManager.recordingState == .recording {
            audioManager.stopRecording()
            await finalizeCurrentSegment(keepPausedState: false)
        } else {
            audioManager.stopRecording()
        }
    }

    // MARK: - Submit

    func submitForProcessing() async {
        isSubmitting = true
        submitError = nil
        logDebug("Submit for processing tapped")
        defer { isSubmitting = false }

        await stopAudio()
        await refreshPendingSegmentTranscripts()
        await prepareMergedRecordingFileIfNeeded()

        guard let recordingFilePath = session.recordingFilePath,
              FileManager.default.fileExists(atPath: recordingFilePath) else {
            submitError = "Please record audio before submitting the consultation."
            logDebug("Submit blocked: merged recording missing")
            return
        }

        guard let uid = await supabase.currentUserId else {
            submitError = "Session expired. Please sign in again."
            logDebug("Submit blocked: no current user token")
            return
        }

        if network.isConnected {
            logDebug("Submitting online to pipeline; file=\((session.recordingFilePath as NSString?)?.lastPathComponent ?? "none"), transcriptChars=\(session.rawTranscript.count)")
            session.syncStatus = .syncing
            processingViewModel.reset()
            let result = await submitOnline(actorId: uid)
            switch result {
            case .success(let response):
                applySuccessfulSubmission(response)
                AuditLogger.log(
                    action: "consultation_submitted",
                    actorId: uid.uuidString,
                    entityId: response.consultation.id.uuidString,
                    entityType: "consultation",
                    details: "capture_source=mobile_app"
                )
                logDebug("Submit succeeded; consultationId=\(response.consultation.id.uuidString)")
            case .failure(let error):
                session.syncStatus = .failed
                session.pipelineStage = .failed
                processingViewModel.fail(error.localizedDescription)
                submitError = "Sync failed: \(error.localizedDescription). Saved locally for retry."
                logDebug("Submit failed; queued locally: \(error.localizedDescription)")
                await queueForRetry()
            }
        } else {
            // Offline path
            logDebug("Offline submit path; queueing consultation locally")
            await queueForRetry()
            AuditLogger.log(
                action: "consultation_queued_offline",
                actorId: uid.uuidString,
                entityId: session.id.uuidString,
                entityType: "offline_session"
            )
        }
    }

    func saveLocally() async {
        logDebug("Save draft tapped")
        await queueForRetry()
    }

    func retrySync() async {
        guard let uid = await supabase.currentUserId else { return }
        logDebug("Manual retry sync tapped")
        processingViewModel.advance(to: .retrying)
        let result = await syncEngine.submitNow(session, actorId: uid)
        switch result {
        case .success(let response):
            applySuccessfulSubmission(response)
            logDebug("Manual retry succeeded; consultationId=\(response.consultation.id.uuidString)")
        case .failure(let error):
            processingViewModel.fail(error.localizedDescription)
            submitError = error.localizedDescription
            logDebug("Manual retry failed: \(error.localizedDescription)")
        }
    }

    private func submitOnline(actorId _: UUID) async -> Result<ProcessConsultationResponse, Error> {
        do {
            let response = try await pipelineService.process(session: session) { [weak self] stage in
                guard let self else { return }
                self.processingViewModel.advance(to: stage)
                self.session.pipelineStage = stage
            }
            return .success(response)
        } catch {
            return .failure(error)
        }
    }

    private func applySuccessfulSubmission(_ response: ProcessConsultationResponse) {
        session.syncStatus = .synced
        session.pipelineStage = .readyForReview
        session.remoteSourceConsultationId = response.sourceConsultationId ?? response.consultation.id
        session.sourceConsultationId = response.sourceConsultationId
        session.backendConsultationId = response.consultation.id
        session.patientAudioURL = response.patientAudioURL
        session.detectedLanguage = response.detectedLanguage
        if !response.transcript.isEmpty {
            session.rawTranscript = response.transcript
        }
        processingViewModel.complete(note: response.pipelineNote)
        submittedConsultationId = response.consultation.id
        didSubmitSuccessfully = true
        logDebug("Pipeline complete; detectedLanguage=\(response.detectedLanguage), patientAudio=\(response.patientAudioURL != nil ? "yes" : "no")")
    }

    private func queueForRetry() async {
        await stopAudio()
        await prepareMergedRecordingFileIfNeeded()
        session.syncStatus = .local
        session.pipelineStage = .offlineQueued
        processingViewModel.queueOffline(note: "Saved locally and queued for secure upload.")
        offlineQueue.enqueue(session)
        logDebug("Consultation queued locally; mergedFile=\((session.recordingFilePath as NSString?)?.lastPathComponent ?? "none")")
    }

    private func finalizeCurrentSegment(keepPausedState: Bool) async {
        guard let recordedFileURL = audioManager.recordedFileURL,
              FileManager.default.fileExists(atPath: recordedFileURL.path) else {
            logDebug("Finalize segment skipped; no recorded file URL")
            return
        }

        let path = recordedFileURL.path
        if !segmentFilePaths.contains(path) {
            segmentFilePaths.append(path)
            nextSegmentIndex += 1
        }
        logDebug("Finalizing segment \(recordedFileURL.lastPathComponent); keepPaused=\(keepPausedState)")

        do {
            let mergedURL = try attachmentStore.makeMergedRecordingURL(for: session.id)
            try await attachmentStore.mergeRecordings(at: segmentFilePaths, into: mergedURL)
            session.recordingFilePath = mergedURL.path
            logDebug("Merged \(segmentFilePaths.count) segment(s) into \(mergedURL.lastPathComponent)")
        } catch {
            submitError = "Could not prepare the consultation audio: \(error.localizedDescription)"
            logDebug("Audio merge failed: \(error.localizedDescription)")
        }

        isProcessingCapturedSegment = true
        defer {
            isProcessingCapturedSegment = false
            if keepPausedState {
                audioManager.recordingState = .paused
            }
        }

        let result: Result<TranscribeAudioResponse, Error>
        do {
            let response = try await audioUploadService.transcribeAudioFile(at: recordedFileURL, sourceLanguage: session.sourceLanguage)
            result = .success(response)
        } catch {
            result = .failure(error)
        }

        switch result {
        case .success(let response):
            appendTranscriptChunk(response.transcript)
            pendingSegmentTranscriptionPaths.removeAll { $0 == path }
            submitError = nil
            if !response.detectedLanguage.isEmpty {
                session.detectedLanguage = response.detectedLanguage
            }
            stopPendingSegmentRetryLoopIfNeeded()
            logDebug("Segment transcription succeeded; chars=\(response.transcript.count), pending=\(pendingSegmentTranscriptionPaths.count)")
        case .failure(let error):
            if !pendingSegmentTranscriptionPaths.contains(path) {
                pendingSegmentTranscriptionPaths.append(path)
            }
            submitError = segmentTranscriptionMessage(for: error)
            startPendingSegmentRetryLoopIfNeeded()
            logDebug("Segment transcription failed; pending=\(pendingSegmentTranscriptionPaths.count); error=\(error.localizedDescription)")
        }
    }

    private func appendTranscriptChunk(_ transcript: String) {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let existing = session.rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        if existing.isEmpty {
            session.rawTranscript = trimmed
        } else {
            session.rawTranscript = existing + "\n\n" + trimmed
        }
    }

    private func refreshPendingSegmentTranscripts() async {
        guard network.isConnected, !pendingSegmentTranscriptionPaths.isEmpty, !isRefreshingPendingSegments else { return }
        isRefreshingPendingSegments = true
        defer { isRefreshingPendingSegments = false }
        logDebug("Refreshing \(pendingSegmentTranscriptionPaths.count) pending segment transcript(s)")

        var remainingPaths: [String] = []
        for path in pendingSegmentTranscriptionPaths {
            let fileURL = URL(fileURLWithPath: path)
            guard FileManager.default.fileExists(atPath: fileURL.path) else { continue }

            do {
                let response = try await audioUploadService.transcribeAudioFile(at: fileURL, sourceLanguage: session.sourceLanguage)
                appendTranscriptChunk(response.transcript)
                if !response.detectedLanguage.isEmpty {
                    session.detectedLanguage = response.detectedLanguage
                }
                logDebug("Pending segment retry succeeded for \(fileURL.lastPathComponent)")
            } catch {
                remainingPaths.append(path)
                logDebug("Pending segment retry failed for \(fileURL.lastPathComponent): \(error.localizedDescription)")
            }
        }

        pendingSegmentTranscriptionPaths = remainingPaths
        if remainingPaths.isEmpty {
            submitError = nil
            stopPendingSegmentRetryLoopIfNeeded()
            logDebug("All pending segment transcripts are now synced")
        } else {
            submitError = "Audio saved locally. Retrying segment transcription in the background until the backend is reachable."
        }
    }

    private func prepareMergedRecordingFileIfNeeded() async {
        guard !segmentFilePaths.isEmpty else { return }
        do {
            let mergedURL = try attachmentStore.makeMergedRecordingURL(for: session.id)
            try await attachmentStore.mergeRecordings(at: segmentFilePaths, into: mergedURL)
            session.recordingFilePath = mergedURL.path
            logDebug("Prepared merged recording \(mergedURL.lastPathComponent) for submit")
        } catch {
            submitError = "Could not prepare the consultation audio: \(error.localizedDescription)"
            logDebug("Prepare merged recording failed: \(error.localizedDescription)")
        }
    }

    private func segmentTranscriptionMessage(for error: Error) -> String {
        let message = error.localizedDescription

        if message.localizedCaseInsensitiveContains("providers are currently unreachable")
            || message.localizedCaseInsensitiveContains("providers_unreachable") {
            return "Audio saved locally. Retrying segment transcription in the background until the backend is reachable."
        }

        if message.localizedCaseInsensitiveContains("Google STT fallback does not support uploaded audio type") {
            return "Audio saved locally. Retrying segment transcription in the background with Sarvam as soon as the backend is reachable."
        }

        if message.localizedCaseInsensitiveContains("fetch failed") || message.localizedCaseInsensitiveContains("could not connect") {
            return "Audio saved locally. Retrying segment transcription in the background until the Sarvam backend is reachable."
        }

        return "Audio saved locally. Retrying segment transcription in the background: \(message)"
    }

    private func startPendingSegmentRetryLoopIfNeeded() {
        guard segmentRetryTask == nil, !pendingSegmentTranscriptionPaths.isEmpty else { return }
        logDebug("Starting pending segment retry loop")

        segmentRetryTask = Task { [weak self] in
            guard let self else { return }

            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: segmentRetryDelayNanoseconds)
                guard !Task.isCancelled else { break }

                await MainActor.run {
                    guard !pendingSegmentTranscriptionPaths.isEmpty else {
                        stopPendingSegmentRetryLoopIfNeeded()
                        return
                    }
                }

                await refreshPendingSegmentTranscripts()

                let shouldStop = await MainActor.run { pendingSegmentTranscriptionPaths.isEmpty }
                if shouldStop {
                    await MainActor.run {
                        stopPendingSegmentRetryLoopIfNeeded()
                    }
                    break
                }
            }
        }
    }

    private func stopPendingSegmentRetryLoopIfNeeded() {
        guard pendingSegmentTranscriptionPaths.isEmpty else { return }
        segmentRetryTask?.cancel()
        segmentRetryTask = nil
        logDebug("Stopped pending segment retry loop")
    }

    var debugSnapshot: [String] {
        [
            "Recording state: \(recordingStateLabel)",
            "Elapsed: \(audioManager.elapsedFormatted)",
            "Network connected: \(network.isConnected ? "Yes" : "No")",
            "Pending segments: \(pendingSegmentTranscriptionPaths.count)",
            "Refreshing pending: \(isRefreshingPendingSegments ? "Yes" : "No")",
            "Segment count: \(segmentFilePaths.count)",
            "Merged file ready: \(session.recordingFilePath != nil ? "Yes" : "No")",
            "Pipeline stage: \(processingViewModel.stage.rawValue)",
            "Detected language: \(session.detectedLanguage ?? "Not set")",
            "Backend: \(BackendAPIClient.shared.baseURL?.absoluteString ?? "Missing URL")"
        ]
    }

    var recordingStateLabel: String {
        switch audioManager.recordingState {
        case .idle: return "Idle"
        case .recording: return "Recording"
        case .paused: return "Paused"
        case .stopped: return "Stopped"
        }
    }

    private func logDebug(_ message: String) {
        let event = DebugEvent(timestamp: Date(), message: message)
        debugEvents.insert(event, at: 0)
        if debugEvents.count > 25 {
            debugEvents.removeLast(debugEvents.count - 25)
        }
        print("[ConsultationDebug] \(message)")
    }
}
#else
@Observable
@MainActor
final class ConsultationSessionViewModel {
    private let offlineQueue = OfflineQueueManager.shared
    private let attachmentStore = ConsultationAttachmentStore.shared

    var session: ConsultationSession
    var audioManager = AudioCaptureManager()
    var processingViewModel = ConsultationProcessingViewModel()
    var isSubmitting = false
    var isProcessingCapturedSegment = false
    var submitError: String? = nil
    var didSubmitSuccessfully = false
    var submittedConsultationId: UUID? = nil
    var availableEncounters: [Encounter] = []
    var selectedEncounterId: UUID? = nil

    init(patient: Patient) {
        self.session = ConsultationSession(
            patientId: patient.id,
            patientName: patient.fullName,
            patientInternalId: patient.internalPatientId,
            encounterId: UUID()
        )
    }

    func loadEncounters() async {
        availableEncounters = []
    }

    func startAudio() async {
        let permissionsGranted = await audioManager.requestPermissions(consultationLanguage: session.sourceLanguage)
        guard permissionsGranted else { return }
        do {
            let outputURL = try attachmentStore.makeRecordingURL(for: session.id)
            session.recordingFilePath = outputURL.path
            try audioManager.startRecording(outputURL: outputURL)
        } catch {
            submitError = "Could not start audio capture: \(error.localizedDescription)"
        }
    }

    func pauseAudio() async {
        audioManager.pauseRecording()
    }

    func resumeAudio() async {
        do {
            let outputURL = try attachmentStore.makeRecordingURL(for: session.id)
            try audioManager.resumeRecording(outputURL: outputURL)
        } catch {
            submitError = "Could not resume audio capture: \(error.localizedDescription)"
        }
    }

    func stopAudio() async {
        audioManager.stopRecording()
        if let recordedFileURL = audioManager.recordedFileURL {
            session.recordingFilePath = recordedFileURL.path
        }
        let transcript = audioManager.liveTranscript
        if !transcript.isEmpty {
            session.rawTranscript = transcript
        }
    }

    func submitForProcessing() async {
        isSubmitting = true
        defer { isSubmitting = false }
        await queueForRetry(message: "Secure backend processing is unavailable in this build. The consultation was saved locally.")
    }

    func saveLocally() async {
        await queueForRetry(message: "Consultation saved locally.")
    }

    func retrySync() async {
        submitError = "Secure backend processing is unavailable in this build."
    }

    private func queueForRetry(message: String) async {
        await stopAudio()
        session.syncStatus = .local
        session.pipelineStage = .offlineQueued
        offlineQueue.enqueue(session)
        processingViewModel.queueOffline(note: message)
        submitError = message
    }
}
#endif
