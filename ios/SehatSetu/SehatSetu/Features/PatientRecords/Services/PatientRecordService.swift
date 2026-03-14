import Foundation

#if canImport(Supabase)
import Supabase
#endif

#if canImport(Supabase)
@MainActor
final class PatientRecordService {
    static let shared = PatientRecordService()

    private let supabase = SupabaseManager.shared
    private let patientSelectColumns = "id, internal_id, abha_number, first_name, last_name, dob, gender, phone, created_at"

    private init() {}

    func fetchRecentPatients(limit: Int = 20) async throws -> [Patient] {
        try await supabase.client
            .from("patients")
            .select(patientSelectColumns)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .value
    }

    func searchPatients(query: String, limit: Int = 20) async throws -> [Patient] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }

        return try await supabase.client
            .from("patients")
            .select(patientSelectColumns)
            .or("first_name.ilike.%\(trimmed)%,last_name.ilike.%\(trimmed)%,phone.ilike.%\(trimmed)%,internal_id.ilike.%\(trimmed)%,abha_number.ilike.%\(trimmed)%")
            .order("first_name", ascending: true)
            .limit(limit)
            .execute()
            .value
    }

    func fetchRecord(for patient: Patient) async throws -> PatientRecordHistory {
        let encounters: [Encounter] = try await supabase.client
            .from("encounters")
            .select()
            .eq("patient_id", value: patient.id.uuidString)
            .order("created_at", ascending: false)
            .execute()
            .value

        let consultations: [Consultation] = try await supabase.client
            .from("consultations")
            .select()
            .eq("patient_id", value: patient.id.uuidString)
            .order("created_at", ascending: false)
            .execute()
            .value

        let prescriptions: [PrescriptionRecord] = try await supabase.client
            .from("prescriptions")
            .select("*, prescription_items(*)")
            .eq("patient_id", value: patient.id.uuidString)
            .order("created_at", ascending: false)
            .execute()
            .value

        let timelineEvents: [TimelineEvent] = try await supabase.client
            .from("timeline_events")
            .select()
            .eq("patient_id", value: patient.id.uuidString)
            .order("occurred_at", ascending: false)
            .execute()
            .value

        return PatientRecordHistory(
            patient: patient,
            latestEncounter: encounters.first,
            latestConsultation: consultations.first,
            latestPrescription: prescriptions.first,
            encounters: encounters,
            consultations: consultations,
            prescriptions: prescriptions,
            timelineEvents: timelineEvents
        )
    }
}
#else
@MainActor
final class PatientRecordService {
    static let shared = PatientRecordService()

    private init() {}

    func fetchRecentPatients(limit: Int = 20) async throws -> [Patient] {
        let _ = limit
        return []
    }

    func searchPatients(query: String, limit: Int = 20) async throws -> [Patient] {
        let _ = query
        let _ = limit
        return []
    }

    func fetchRecord(for patient: Patient) async throws -> PatientRecordHistory {
        PatientRecordHistory(
            patient: patient,
            latestEncounter: nil,
            latestConsultation: nil,
            latestPrescription: nil,
            encounters: [],
            consultations: [],
            prescriptions: [],
            timelineEvents: []
        )
    }
}
#endif
