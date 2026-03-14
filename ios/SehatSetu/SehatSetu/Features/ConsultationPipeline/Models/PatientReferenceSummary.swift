import Foundation

struct PatientReferenceSummary: Identifiable, Codable, Hashable {
    let patient: Patient
    let latestEncounter: Encounter?
    let latestConsultation: Consultation?
    let pendingDraft: SourceConsultation?
    let lastUpdatedAt: Date

    var id: UUID { patient.id }

    var hasPendingDraft: Bool {
        guard let pendingDraft else { return false }
        switch pendingDraft.ingestionStatus {
        case .received, .processing, .completed, .failed:
            return true
        }
    }
}
