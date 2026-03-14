import Foundation
import Observation

@Observable
@MainActor
final class PatientReferenceViewModel {
    let summary: PatientReferenceSummary

    init(summary: PatientReferenceSummary) {
        self.summary = summary
    }

    var actionTitle: String {
        summary.hasPendingDraft ? "Continue Review" : "Start Consultation"
    }

    var statusLine: String {
        if let consultation = summary.latestConsultation {
            return "Latest consultation: \(consultation.status.displayLabel)"
        }
        if summary.hasPendingDraft {
            return "A recent draft is awaiting review."
        }
        return "No recent consultation on record."
    }
}
