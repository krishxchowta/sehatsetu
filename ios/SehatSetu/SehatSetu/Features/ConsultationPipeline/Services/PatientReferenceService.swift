import Foundation

#if canImport(Supabase)
import Supabase
#endif

#if canImport(Supabase)
@MainActor
final class PatientReferenceService {
    static let shared = PatientReferenceService()

    private let supabase = SupabaseManager.shared
    private let repository = ConsultationRepository.shared

    private init() {}

    func fetchSummary(for patient: Patient) async throws -> PatientReferenceSummary {
        async let latestEncounter = fetchLatestEncounter(patientId: patient.id)
        async let latestConsultation = repository.fetchLatestConsultation(patientId: patient.id)
        async let pendingDraft = repository.fetchLatestSourceConsultation(patientId: patient.id)

        return PatientReferenceSummary(
            patient: patient,
            latestEncounter: try await latestEncounter,
            latestConsultation: try await latestConsultation,
            pendingDraft: try await pendingDraft,
            lastUpdatedAt: Date()
        )
    }

    private func fetchLatestEncounter(patientId: UUID) async throws -> Encounter? {
        let encounters: [Encounter] = try await supabase.client
            .from("encounters")
            .select()
            .eq("patient_id", value: patientId.uuidString)
            .order("created_at", ascending: false)
            .limit(1)
            .execute()
            .value
        return encounters.first
    }
}
#else
@MainActor
final class PatientReferenceService {
    static let shared = PatientReferenceService()

    private init() {}

    func fetchSummary(for patient: Patient) async throws -> PatientReferenceSummary {
        PatientReferenceSummary(
            patient: patient,
            latestEncounter: nil,
            latestConsultation: nil,
            pendingDraft: nil,
            lastUpdatedAt: Date()
        )
    }
}
#endif
