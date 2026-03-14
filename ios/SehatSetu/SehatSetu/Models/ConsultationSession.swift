import Foundation

// MARK: - Sync Status

enum SyncStatus: String, Codable, CaseIterable {
    case local       // Saved only on device, not yet attempted
    case syncing     // Upload in progress
    case synced      // Successfully uploaded and confirmed
    case failed      // All retries exhausted

    var displayLabel: String {
        switch self {
        case .local:    return "Saved locally"
        case .syncing:  return "Syncing…"
        case .synced:   return "Synced"
        case .failed:   return "Sync failed"
        }
    }

    var icon: String {
        switch self {
        case .local:    return "arrow.up.circle"
        case .syncing:  return "arrow.triangle.2.circlepath"
        case .synced:   return "checkmark.circle.fill"
        case .failed:   return "exclamationmark.triangle.fill"
        }
    }

    var isTerminal: Bool {
        self == .synced || self == .failed
    }
}

// MARK: - Consultation Session (local in-memory + offline model)

/// Represents a doctor's active or saved consultation session on-device.
/// Persisted locally via OfflineQueueManager before sync to Supabase.
struct ConsultationSession: Codable, Identifiable {
    var id: UUID = UUID()
    var patientId: UUID
    var patientName: String
    var patientInternalId: String
    var encounterId: UUID
    var sourceLanguage: String = "English"
    var doctorLanguage: String = "English"
    var rawTranscript: String = ""
    var translatedTranscriptPlaceholder: String? = nil
    var notes: String = ""
    var capturedAt: Date = Date()
    var syncStatus: SyncStatus = .local
    var remoteSourceConsultationId: UUID? = nil
    var sourceConsultationId: UUID? = nil
    var backendConsultationId: UUID? = nil
    var recordingFilePath: String? = nil
    var patientAudioURL: String? = nil
    var detectedLanguage: String? = nil
    var pipelineStage: ConsultationPipelineStage = .idle
    var retryCount: Int = 0
    var lastSyncAttempt: Date? = nil
    var errorMessage: String? = nil

    /// Combined transcript content for submission
    var effectiveTranscript: String {
        let combined = [rawTranscript, notes].filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return combined.joined(separator: "\n\n---\n\n")
    }

    var canRetry: Bool {
        syncStatus == .failed && retryCount < 5
    }
}

// MARK: - Supported Languages

struct SupportedLanguages {
    static let all: [String] = [
        "English",
        "Hindi",
        "Bengali",
        "Telugu",
        "Marathi",
        "Tamil",
        "Gujarati",
        "Kannada",
        "Malayalam",
        "Odia",
        "Punjabi",
        "Tulu",
        "Urdu"
    ]
}
