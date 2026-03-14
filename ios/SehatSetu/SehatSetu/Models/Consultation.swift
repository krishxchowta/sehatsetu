import Foundation

// MARK: - Consultation (structured output from pipeline)

struct Consultation: Codable, Identifiable, Hashable {
    let id: UUID
    let patientId: UUID
    let encounterId: UUID
    let status: ConsultationStatus
    let preferredLanguage: String
    let consultationLanguage: String
    let origin: String
    let summaryData: SummaryData?
    let notes: String?
    let sourceConsultationId: UUID?
    let chiefComplaint: String?
    let symptoms: [String]?
    let diagnosis: String?
    let prescription: [PrescriptionSuggestion]?
    let diagnosticTests: [String]?
    let followupInstructions: String?
    let originalLanguage: String?
    let translatedPatientSpeech: String?
    let patientExplanationAudioPath: String?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case patientId = "patient_id"
        case encounterId = "encounter_id"
        case status
        case preferredLanguage = "preferred_language"
        case consultationLanguage = "consultation_language"
        case origin
        case summaryData = "summary_data"
        case notes
        case sourceConsultationId = "source_consultation_id"
        case chiefComplaint = "chief_complaint"
        case symptoms
        case diagnosis
        case prescription
        case diagnosticTests = "diagnostic_tests"
        case followupInstructions = "followup_instructions"
        case originalLanguage = "original_language"
        case translatedPatientSpeech = "translated_patient_speech"
        case patientExplanationAudioPath = "patient_explanation_audio_path"
        case createdAt = "created_at"
    }

    enum ConsultationStatus: String, Codable, Hashable {
        case draft
        case pendingApproval = "pending_approval"
        case underReview = "under_review"
        case approved
        case rejected
        case archived

        var displayLabel: String {
            switch self {
            case .draft:       return "Draft"
            case .pendingApproval: return "Pending Approval"
            case .underReview: return "Under Review"
            case .approved:    return "Approved"
            case .rejected:    return "Rejected"
            case .archived:    return "Archived"
            }
        }
    }

    struct SummaryData: Codable, Hashable {
        let chiefComplaint: String?
        let clinicalNotes: String?
        let symptoms: [String]?
        let provisionalImpression: String?
        let recommendedTests: [String]?
        let prescriptionSuggestions: [PrescriptionSuggestion]?
        let followUpSuggestion: String?
        let translatedPatientSpeech: String?
        let originalLanguage: String?

        enum CodingKeys: String, CodingKey {
            case chiefComplaint = "chief_complaint"
            case clinicalNotes = "clinical_notes"
            case symptoms
            case provisionalImpression = "provisional_impression"
            case recommendedTests = "recommended_tests"
            case prescriptionSuggestions = "prescription_suggestions"
            case followUpSuggestion = "follow_up_suggestion"
            case translatedPatientSpeech = "translated_patient_speech"
            case originalLanguage = "original_language"
        }
    }

    struct PrescriptionSuggestion: Codable, Identifiable, Hashable {
        let id: UUID?
        let name: String?
        let dosage: String?
        let frequency: String?
        let duration: String?

        enum CodingKeys: String, CodingKey {
            case id
            case name
            case drug
            case dosage
            case frequency
            case duration
        }

        init(id: UUID?, name: String?, dosage: String?, frequency: String?, duration: String?) {
            self.id = id
            self.name = name
            self.dosage = dosage
            self.frequency = frequency
            self.duration = duration
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decodeIfPresent(UUID.self, forKey: .id)
            name =
                try container.decodeIfPresent(String.self, forKey: .name)
                ?? container.decodeIfPresent(String.self, forKey: .drug)
            dosage = try container.decodeIfPresent(String.self, forKey: .dosage)
            frequency = try container.decodeIfPresent(String.self, forKey: .frequency)
            duration = try container.decodeIfPresent(String.self, forKey: .duration)
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeIfPresent(id, forKey: .id)
            try container.encodeIfPresent(name, forKey: .name)
            try container.encodeIfPresent(dosage, forKey: .dosage)
            try container.encodeIfPresent(frequency, forKey: .frequency)
            try container.encodeIfPresent(duration, forKey: .duration)
        }

        var drugFallback: String {
            name ?? "Medication pending review"
        }
    }
}

extension Consultation {
    var displayChiefComplaint: String? {
        chiefComplaint ?? summaryData?.chiefComplaint
    }

    var displaySymptoms: [String] {
        symptoms ?? summaryData?.symptoms ?? []
    }

    var displayDiagnosis: String? {
        diagnosis ?? summaryData?.provisionalImpression
    }

    var displayNotes: String? {
        notes ?? summaryData?.clinicalNotes
    }

    var displayPrescription: [PrescriptionSuggestion] {
        prescription ?? summaryData?.prescriptionSuggestions ?? []
    }

    var displayDiagnosticTests: [String] {
        diagnosticTests ?? summaryData?.recommendedTests ?? []
    }

    var displayFollowUpInstructions: String? {
        followupInstructions ?? summaryData?.followUpSuggestion
    }

    var displayTranslatedPatientSpeech: String? {
        translatedPatientSpeech ?? summaryData?.translatedPatientSpeech
    }

    var displayOriginalLanguage: String? {
        originalLanguage ?? summaryData?.originalLanguage
    }
}
