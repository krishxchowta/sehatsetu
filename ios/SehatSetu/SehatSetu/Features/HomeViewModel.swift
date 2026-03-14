import Foundation
import Observation

#if canImport(Supabase)
import Supabase
#endif

#if canImport(Supabase)
@Observable
@MainActor
final class HomeViewModel {
    private let supabase = SupabaseManager.shared
    private let prescriptionService = PrescriptionService.shared
    private let patientSelectColumns = "id, internal_id, abha_number, first_name, last_name, dob, gender, phone, created_at"

    var pendingDrafts: [SourceConsultation] = []
    var recentPatients: [Patient] = []
    var isLoading = false
    var errorMessage: String? = nil
    var prescriptionMessage: String? = nil

    func loadTodayData() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadPendingDrafts() }
            group.addTask { await self.loadRecentPatients() }
        }
    }

    private func loadPendingDrafts() async {
        guard let uid = await supabase.currentUserId else { return }
        do {
            let drafts: [SourceConsultation] = try await supabase.client
                .from("source_consultations")
                .select()
                .eq("doctor_id", value: uid.uuidString)
                .in("ingestion_status", values: ["received", "processing", "completed", "failed"])
                .order("created_at", ascending: false)
                .limit(10)
                .execute()
                .value
            pendingDrafts = drafts
        } catch {
            print("[HomeVM] Pending drafts load error: \(error)")
        }
    }

    private func loadRecentPatients() async {
        do {
            let patients: [Patient] = try await supabase.client
                .from("patients")
                .select(patientSelectColumns)
                .order("created_at", ascending: false)
                .limit(20)
                .execute()
                .value
            recentPatients = patients
        } catch {
            print("[HomeVM] Recent patients load error: \(error)")
        }
    }

    func issuePrescription(
        for patient: Patient,
        consultationId: UUID? = nil,
        medications: [PrescriptionDraftItem]
    ) async -> Bool {
        do {
            _ = try await prescriptionService.issuePrescription(
                for: patient,
                consultationId: consultationId,
                medications: medications
            )
            prescriptionMessage = "Prescription issued for \(patient.fullName) and added to the pharmacy workflow."
            return true
        } catch {
            prescriptionMessage = "Could not issue the prescription: \(error.localizedDescription)"
            return false
        }
    }
}
#else
@Observable
@MainActor
final class HomeViewModel {
    var pendingDrafts: [SourceConsultation] = []
    var recentPatients: [Patient] = []
    var isLoading = false
    var errorMessage: String? = nil
    var prescriptionMessage: String? = nil

    func loadTodayData() async {
        pendingDrafts = []
        recentPatients = []
        errorMessage = "Supabase SDK is not integrated. Home data is unavailable."
    }

    func issuePrescription(
        for patient: Patient,
        consultationId: UUID? = nil,
        medications: [PrescriptionDraftItem]
    ) async -> Bool {
        let _ = patient
        let _ = consultationId
        let _ = medications
        prescriptionMessage = "Supabase SDK is not integrated. Prescription workflow is unavailable."
        return false
    }
}
#endif
