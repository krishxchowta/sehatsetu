import Foundation

struct TranscribeAudioResponse: Decodable, Hashable {
    let transcript: String
    let detectedLanguage: String
    let languageCode: String?

    enum CodingKeys: String, CodingKey {
        case transcript
        case detectedLanguage
        case languageCode = "language_code"
    }
}

struct ProcessConsultationResponse: Decodable, Hashable {
    let sourceConsultationId: UUID?
    let consultation: Consultation
    let transcript: String
    let detectedLanguage: String
    let patientAudioURL: String?
    let status: String
    let pipelineNote: String?
    let approvalEndpoint: String?

    enum CodingKeys: String, CodingKey {
        case sourceConsultationId
        case consultation
        case transcript
        case detectedLanguage
        case patientAudioURL
        case status
        case pipelineNote
        case approvalEndpoint
        case languageCode = "language_code"
        case patientAudioBase64 = "patient_audio_base64"
        case patientAudioLegacyURL = "patient_audio_url"
        case pipelineLegacyNote = "pipeline_note"
        case approvalLegacyEndpoint = "approval_endpoint"
        case sourceConsultationLegacyId = "source_consultation_id"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        consultation = try container.decode(Consultation.self, forKey: .consultation)
        transcript = try container.decodeIfPresent(String.self, forKey: .transcript) ?? ""
        let detectedLanguageValue = try container.decodeIfPresent(String.self, forKey: .detectedLanguage)
        let legacyLanguageCode = try container.decodeIfPresent(String.self, forKey: .languageCode)
        detectedLanguage = detectedLanguageValue ?? legacyLanguageCode ?? consultation.originalLanguage ?? consultation.consultationLanguage

        let sourceConsultationValue = try container.decodeIfPresent(UUID.self, forKey: .sourceConsultationId)
        let legacySourceConsultationValue = try container.decodeIfPresent(UUID.self, forKey: .sourceConsultationLegacyId)
        sourceConsultationId = sourceConsultationValue ?? legacySourceConsultationValue ?? consultation.sourceConsultationId
        status = try container.decodeIfPresent(String.self, forKey: .status) ?? consultation.status.rawValue
        let directPipelineNote = try container.decodeIfPresent(String.self, forKey: .pipelineNote)
        let legacyPipelineNote = try container.decodeIfPresent(String.self, forKey: .pipelineLegacyNote)
        pipelineNote = directPipelineNote ?? legacyPipelineNote

        let directApprovalEndpoint = try container.decodeIfPresent(String.self, forKey: .approvalEndpoint)
        let legacyApprovalEndpoint = try container.decodeIfPresent(String.self, forKey: .approvalLegacyEndpoint)
        approvalEndpoint = directApprovalEndpoint ?? legacyApprovalEndpoint

        let directPatientAudioURL = try container.decodeIfPresent(String.self, forKey: .patientAudioURL)
        let legacyPatientAudioURL = try container.decodeIfPresent(String.self, forKey: .patientAudioLegacyURL)
        let directAudioURL = directPatientAudioURL ?? legacyPatientAudioURL ?? consultation.patientExplanationAudioPath
        if let base64 = try container.decodeIfPresent(String.self, forKey: .patientAudioBase64),
           !base64.isEmpty {
            patientAudioURL = "data:audio/mpeg;base64,\(base64)"
        } else {
            patientAudioURL = directAudioURL
        }
    }

    init(
        sourceConsultationId: UUID?,
        consultation: Consultation,
        transcript: String,
        detectedLanguage: String,
        patientAudioURL: String?,
        status: String,
        pipelineNote: String?,
        approvalEndpoint: String?
    ) {
        self.sourceConsultationId = sourceConsultationId
        self.consultation = consultation
        self.transcript = transcript
        self.detectedLanguage = detectedLanguage
        self.patientAudioURL = patientAudioURL
        self.status = status
        self.pipelineNote = pipelineNote
        self.approvalEndpoint = approvalEndpoint
    }
}

struct ApproveConsultationResponse: Decodable, Hashable {
    let consultation: Consultation
    let routedTo: [String]
    let message: String

    enum CodingKeys: String, CodingKey {
        case consultation
        case routedTo = "routed_to"
        case message
    }
}

struct SpeechAudioAsset: Decodable, Hashable {
    let urlString: String?
    let mimeType: String
}
