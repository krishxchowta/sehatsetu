import Foundation

enum ConsultationPipelineStage: String, Codable, CaseIterable, Hashable {
    case idle
    case uploadingAudio = "uploading_audio"
    case transcribing
    case extracting
    case savingConsultation = "saving_consultation"
    case generatingPatientAudio = "generating_patient_audio"
    case readyForReview = "ready_for_review"
    case offlineQueued = "offline_queued"
    case retrying
    case failed

    var title: String {
        switch self {
        case .idle:
            return "Ready"
        case .uploadingAudio:
            return "Uploading Audio"
        case .transcribing:
            return "Transcribing"
        case .extracting:
            return "Extracting Clinical Record"
        case .savingConsultation:
            return "Saving Consultation"
        case .generatingPatientAudio:
            return "Generating Doctor Audio"
        case .readyForReview:
            return "Ready for Review"
        case .offlineQueued:
            return "Saved Locally"
        case .retrying:
            return "Retrying Sync"
        case .failed:
            return "Processing Failed"
        }
    }

    var detail: String {
        switch self {
        case .idle:
            return "Audio, notes, and transcript are ready to submit."
        case .uploadingAudio:
            return "Uploading the recorded consultation securely."
        case .transcribing:
            return "Converting multilingual speech into transcript text."
        case .extracting:
            return "Structuring symptoms, prescription, tests, and follow-up."
        case .savingConsultation:
            return "Saving the consultation for doctor review."
        case .generatingPatientAudio:
            return "Preparing an audio briefing in the doctor's language."
        case .readyForReview:
            return "Consultation is ready for doctor review and approval."
        case .offlineQueued:
            return "Saved on device and will retry when the network returns."
        case .retrying:
            return "Retrying submission from the local queue."
        case .failed:
            return "The consultation could not be processed yet."
        }
    }

    var isTerminal: Bool {
        self == .readyForReview || self == .offlineQueued || self == .failed
    }
}
