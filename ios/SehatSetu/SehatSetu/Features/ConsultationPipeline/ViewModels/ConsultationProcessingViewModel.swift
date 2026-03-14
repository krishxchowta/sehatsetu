import Foundation
import Observation

@Observable
@MainActor
final class ConsultationProcessingViewModel {
    var stage: ConsultationPipelineStage = .idle
    var errorMessage: String? = nil
    var pipelineNote: String? = nil

    func reset() {
        stage = .idle
        errorMessage = nil
        pipelineNote = nil
    }

    func advance(to newStage: ConsultationPipelineStage) {
        stage = newStage
        if newStage != .failed {
            errorMessage = nil
        }
    }

    func complete(note: String?) {
        stage = .readyForReview
        pipelineNote = note
        errorMessage = nil
    }

    func queueOffline(note: String?) {
        stage = .offlineQueued
        pipelineNote = note
        errorMessage = nil
    }

    func fail(_ message: String) {
        stage = .failed
        errorMessage = message
    }
}
