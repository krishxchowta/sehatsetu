import Foundation
import Observation

@Observable
@MainActor
final class PatientRecordDetailViewModel {
    private let patient: Patient
    private let recordService = PatientRecordService.shared
    private let prescriptionService = PrescriptionService.shared

    var record: PatientRecordHistory? = nil
    var isLoading: Bool = false
    var isSubmittingPrescription: Bool = false
    var errorMessage: String? = nil
    var prescriptionMessage: String? = nil

    init(patient: Patient) {
        self.patient = patient
    }

    var patientSummary: Patient {
        record?.patient ?? patient
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            record = try await recordService.fetchRecord(for: patient)
        } catch {
            errorMessage = "Could not load patient record: \(error.localizedDescription)"
        }
    }

    func issuePrescription(medications: [PrescriptionDraftItem]) async -> Bool {
        isSubmittingPrescription = true
        prescriptionMessage = nil
        defer { isSubmittingPrescription = false }

        do {
            let consultationId = record?.latestConsultation?.id
            _ = try await prescriptionService.issuePrescription(
                for: patientSummary,
                consultationId: consultationId,
                medications: medications
            )
            prescriptionMessage = "Prescription issued for \(patientSummary.fullName) and added to the pharmacy workflow."
            await load()
            return true
        } catch {
            prescriptionMessage = "Could not issue the prescription: \(error.localizedDescription)"
            return false
        }
    }
}
