import Foundation

#if canImport(Supabase)
import Supabase
#endif

#if canImport(Supabase)
@MainActor
final class ConsultationRepository {
    static let shared = ConsultationRepository()

    private let supabase = SupabaseManager.shared

    private init() {}

    func fetchConsultation(id: UUID) async throws -> Consultation {
        try await supabase.client
            .from("consultations")
            .select()
            .eq("id", value: id.uuidString)
            .single()
            .execute()
            .value
    }

    func fetchSourceConsultation(id: UUID) async throws -> SourceConsultation {
        try await supabase.client
            .from("source_consultations")
            .select()
            .eq("id", value: id.uuidString)
            .single()
            .execute()
            .value
    }

    func fetchLinkedConsultation(sourceConsultationId: UUID) async throws -> Consultation? {
        let consultations: [Consultation] = try await supabase.client
            .from("consultations")
            .select()
            .eq("source_consultation_id", value: sourceConsultationId.uuidString)
            .limit(1)
            .execute()
            .value
        return consultations.first
    }

    func fetchLatestConsultation(patientId: UUID) async throws -> Consultation? {
        let consultations: [Consultation] = try await supabase.client
            .from("consultations")
            .select()
            .eq("patient_id", value: patientId.uuidString)
            .order("created_at", ascending: false)
            .limit(1)
            .execute()
            .value
        return consultations.first
    }

    func fetchLatestSourceConsultation(patientId: UUID) async throws -> SourceConsultation? {
        let consultations: [SourceConsultation] = try await supabase.client
            .from("source_consultations")
            .select()
            .eq("patient_id", value: patientId.uuidString)
            .order("created_at", ascending: false)
            .limit(1)
            .execute()
            .value
        return consultations.first
    }
}
#else
@MainActor
final class ConsultationRepository {
    static let shared = ConsultationRepository()

    private init() {}

    func fetchConsultation(id: UUID) async throws -> Consultation {
        throw BackendAPIError.server(message: "Supabase SDK is not integrated.")
    }

    func fetchSourceConsultation(id: UUID) async throws -> SourceConsultation {
        throw BackendAPIError.server(message: "Supabase SDK is not integrated.")
    }

    func fetchLinkedConsultation(sourceConsultationId: UUID) async throws -> Consultation? {
        nil
    }

    func fetchLatestConsultation(patientId: UUID) async throws -> Consultation? {
        nil
    }

    func fetchLatestSourceConsultation(patientId: UUID) async throws -> SourceConsultation? {
        nil
    }
}
#endif
