import Foundation

@MainActor
final class ConsultationPipelineService {
    static let shared = ConsultationPipelineService()

    private let audioUploadService = AudioUploadService.shared

    private init() {}

    func process(
        session: ConsultationSession,
        onStageChange: (@MainActor (ConsultationPipelineStage) -> Void)? = nil
    ) async throws -> ProcessConsultationResponse {
        onStageChange?(.uploadingAudio)

        let progressTask = Task { @MainActor in
            let stagedProgression: [ConsultationPipelineStage] = [
                .transcribing,
                .extracting,
                .savingConsultation,
                .generatingPatientAudio,
            ]

            for stage in stagedProgression {
                try? await Task.sleep(nanoseconds: 900_000_000)
                guard !Task.isCancelled else { return }
                onStageChange?(stage)
            }
        }

        defer { progressTask.cancel() }

        let response = try await audioUploadService.processConsultation(for: session)
        onStageChange?(.readyForReview)
        return response
    }
}
