import Foundation
import Observation

@Observable
@MainActor
final class ConsultationApprovalViewModel {
    private let approvalService = ApprovalService.shared

    let playbackService = TTSPlaybackService()

    var isApproving = false
    var routedQueues: [String] = []
    var message: String? = nil
    var errorMessage: String? = nil
    var patientAudioURL: String? = nil

    func configure(with consultation: Consultation?) async {
        patientAudioURL = consultation?.patientExplanationAudioPath
        let doctorFacingSummary = consultation?.displayTranslatedPatientSpeech
            ?? consultation?.displayNotes
            ?? consultation?.displayChiefComplaint
        let fallbackLanguageCode = normalizedSpeechLanguageCode(for: "English")

        if patientAudioURL != playbackService.currentSource
            || doctorFacingSummary != playbackService.currentFallbackText {
            await playbackService.prepare(
                urlString: patientAudioURL,
                fallbackText: doctorFacingSummary,
                fallbackLanguageCode: fallbackLanguageCode
            )
        }
    }

    @discardableResult
    func approve(consultationId: UUID) async -> Bool {
        isApproving = true
        errorMessage = nil
        defer { isApproving = false }

        do {
            let response = try await approvalService.approve(consultationId: consultationId)
            routedQueues = response.routedTo
            message = response.message
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func toggleAudioPlayback() {
        playbackService.togglePlayback()
    }

    private func normalizedSpeechLanguageCode(for language: String) -> String {
        let map: [String: String] = [
            "English": "en-IN",
            "Hindi": "hi-IN",
            "Tamil": "ta-IN",
            "Kannada": "kn-IN",
            "Malayalam": "ml-IN",
            "Telugu": "te-IN"
        ]
        return map[language] ?? "en-IN"
    }
}
