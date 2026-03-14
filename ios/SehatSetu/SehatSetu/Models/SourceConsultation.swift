import Foundation

// MARK: - Source Consultation

/// Matches the `source_consultations` table from Phase 5 schema.
/// This is the primary object submitted by the mobile app.
struct SourceConsultation: Codable, Identifiable, Hashable {
    let id: UUID
    let patientId: UUID
    let encounterId: UUID
    let doctorId: UUID?
    let sourceLanguage: String
    let doctorLanguage: String
    let detectedLanguage: String?
    let rawTranscript: String
    let translatedTranscript: String?
    let ingestionStatus: IngestionStatus
    let captureSource: String
    let audioStoragePath: String?
    let linkedConsultationId: UUID?
    let errorMessage: String?
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case patientId = "patient_id"
        case encounterId = "encounter_id"
        case doctorId = "doctor_id"
        case sourceLanguage = "source_language"
        case doctorLanguage = "doctor_language"
        case detectedLanguage = "detected_language"
        case rawTranscript = "raw_transcript"
        case translatedTranscript = "translated_transcript"
        case ingestionStatus = "ingestion_status"
        case captureSource = "capture_source"
        case audioStoragePath = "audio_storage_path"
        case linkedConsultationId = "linked_consultation_id"
        case errorMessage = "error_message"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    enum IngestionStatus: String, Codable, CaseIterable {
        case received, processing, completed, failed

        var displayLabel: String {
            switch self {
            case .received:   return "Received"
            case .processing: return "Processing…"
            case .completed:  return "Completed"
            case .failed:     return "Failed"
            }
        }

        var color: String {
            switch self {
            case .received:   return "blue"
            case .processing: return "orange"
            case .completed:  return "green"
            case .failed:     return "red"
            }
        }
    }
}

// MARK: - Insert Payload

/// Used when POSTing a new source consultation from the mobile app.
struct NewSourceConsultation: Encodable {
    let patientId: UUID
    let encounterId: UUID
    let doctorId: UUID?
    let sourceLanguage: String
    let doctorLanguage: String
    let rawTranscript: String
    let translatedTranscript: String?
    let ingestionStatus: String = "received"
    let captureSource: String = "mobile_app"
    let detectedLanguage: String? = nil
    let audioStoragePath: String? = nil

    enum CodingKeys: String, CodingKey {
        case patientId = "patient_id"
        case encounterId = "encounter_id"
        case doctorId = "doctor_id"
        case sourceLanguage = "source_language"
        case doctorLanguage = "doctor_language"
        case rawTranscript = "raw_transcript"
        case translatedTranscript = "translated_transcript"
        case ingestionStatus = "ingestion_status"
        case captureSource = "capture_source"
        case detectedLanguage = "detected_language"
        case audioStoragePath = "audio_storage_path"
    }
}
