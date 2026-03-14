import Foundation

#if canImport(Supabase)
import Supabase
#endif

#if canImport(Supabase)
@MainActor
final class PrescriptionService {
    static let shared = PrescriptionService()

    private let supabase = SupabaseManager.shared

    private init() {}

    func issuePrescription(
        for patient: Patient,
        consultationId: UUID? = nil,
        medications: [PrescriptionDraftItem]
    ) async throws -> UUID {
        let validItems = medications.filter { !$0.medicationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !validItems.isEmpty else {
            throw BackendAPIError.server(message: "Add at least one medication before sending to pharmacy.")
        }

        guard let encounter = try await latestEncounter(for: patient.id) else {
            throw BackendAPIError.server(message: "No encounter was found for this patient yet. Start a consultation first, then issue the prescription.")
        }

        guard let doctorId = await supabase.currentUserId else {
            throw BackendAPIError.server(message: "Session expired. Please sign in again.")
        }

        struct PrescriptionInsert: Encodable {
            let patient_id: UUID
            let encounter_id: UUID
            let consultation_id: UUID?
            let doctor_id: UUID
            let status: String
        }

        struct PrescriptionRow: Decodable {
            let id: UUID
        }

        struct PrescriptionItemInsert: Encodable {
            let prescription_id: UUID
            let medication_name: String
            let dosage: String
            let frequency: String
            let duration: String
            let instructions: String?
            let status: String
        }

        struct ActivityInsert: Encodable {
            let type: String
            let title: String
            let description: String
            let patient_id: UUID
            let entity_id: UUID
            let entity_type: String
            let actor_id: UUID
        }

        let created: PrescriptionRow = try await supabase.client
            .from("prescriptions")
            .insert([
                PrescriptionInsert(
                    patient_id: patient.id,
                    encounter_id: encounter.id,
                    consultation_id: consultationId,
                    doctor_id: doctorId,
                    status: "approved"
                )
            ])
            .select("id")
            .single()
            .execute()
            .value

        let itemPayloads = validItems.map { medication in
            PrescriptionItemInsert(
                prescription_id: created.id,
                medication_name: medication.medicationName.trimmingCharacters(in: .whitespacesAndNewlines),
                dosage: medication.dosage.trimmingCharacters(in: .whitespacesAndNewlines),
                frequency: medication.frequency.trimmingCharacters(in: .whitespacesAndNewlines),
                duration: medication.duration.trimmingCharacters(in: .whitespacesAndNewlines),
                instructions: medication.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : medication.instructions.trimmingCharacters(in: .whitespacesAndNewlines),
                status: "pending"
            )
        }

        _ = try await supabase.client
            .from("prescription_items")
            .insert(itemPayloads)
            .execute()

        try? await supabase.client
            .from("activity_events")
            .insert([
                ActivityInsert(
                    type: "prescription_generated",
                    title: "Prescription Issued",
                    description: "Medication order prepared for the pharmacy workflow.",
                    patient_id: patient.id,
                    entity_id: created.id,
                    entity_type: "prescription",
                    actor_id: doctorId
                )
            ])
            .execute()

        return created.id
    }

    private func latestEncounter(for patientId: UUID) async throws -> Encounter? {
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
final class PrescriptionService {
    static let shared = PrescriptionService()

    private init() {}

    func issuePrescription(
        for patient: Patient,
        consultationId: UUID? = nil,
        medications: [PrescriptionDraftItem]
    ) async throws -> UUID {
        let _ = patient
        let _ = consultationId
        let _ = medications
        throw BackendAPIError.server(message: "Supabase SDK is not integrated. Prescription workflow is unavailable.")
    }
}
#endif
