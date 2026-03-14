import Foundation
import Observation

#if canImport(Supabase)
import Supabase
#endif

#if canImport(Supabase)
@Observable
@MainActor
final class PatientLookupViewModel {
    private let supabase = SupabaseManager.shared
    private let patientReferenceService = PatientReferenceService.shared
    private let patientSelectColumns = "id, internal_id, abha_number, first_name, last_name, dob, gender, phone, created_at"

    enum MatchState: Hashable {
        case idle
        case exactMatch
        case multipleMatches
        case notFound
        case lookupError
    }

    var searchQuery: String = ""
    var results: [Patient] = []
    var selectedPatient: Patient? = nil
    var selectedDraftForReview: SourceConsultation? = nil
    var isLoading = false
    var isLoadingPatientSummary = false
    var errorMessage: String? = nil
    var navigateToConsultation = false
    var matchState: MatchState = .idle
    var presentedPatientSummary: PatientReferenceSummary? = nil

    func search() async {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            results = []
            matchState = .idle
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let patients: [Patient] = try await supabase.client
                .from("patients")
                .select(patientSelectColumns)
                .or("first_name.ilike.%\(query)%,last_name.ilike.%\(query)%,phone.ilike.%\(query)%,internal_id.ilike.%\(query)%,abha_number.ilike.%\(query)%")
                .order("first_name", ascending: true)
                .limit(20)
                .execute()
                .value
            results = patients
            matchState = patients.isEmpty ? .notFound : .multipleMatches
        } catch {
            errorMessage = error.localizedDescription
            results = []
            matchState = .lookupError
        }
    }

    func lookupByScannedValue(_ value: String) async {
        isLoading = true
        errorMessage = nil
        matchState = .idle
        defer { isLoading = false }

        do {
            let patients: [Patient] = try await supabase.client
                .from("patients")
                .select(patientSelectColumns)
                .or("internal_id.eq.\(value),abha_number.eq.\(value),phone.eq.\(value)")
                .limit(5)
                .execute()
                .value

            if patients.count == 1, let found = patients.first {
                matchState = .exactMatch
                await presentPatientSummary(for: found)
            } else if !patients.isEmpty {
                results = patients
                searchQuery = value
                matchState = .multipleMatches
            } else {
                searchQuery = value
                await search()
                if results.isEmpty {
                    matchState = .notFound
                }
            }
        } catch {
            errorMessage = error.localizedDescription
            matchState = .lookupError
        }
    }

    func selectPatient(_ patient: Patient) async {
        await presentPatientSummary(for: patient)
    }

    @discardableResult
    func startConsultationFromSummary() -> Patient? {
        guard let patient = presentedPatientSummary?.patient else { return nil }
        selectedPatient = patient
        presentedPatientSummary = nil
        navigateToConsultation = true
        return patient
    }

    @discardableResult
    func continuePendingDraft() -> SourceConsultation? {
        let draft = presentedPatientSummary?.pendingDraft
        selectedDraftForReview = draft
        presentedPatientSummary = nil
        return draft
    }

    func clearSelection() {
        selectedPatient = nil
        selectedDraftForReview = nil
        navigateToConsultation = false
    }

    private func presentPatientSummary(for patient: Patient) async {
        isLoadingPatientSummary = true
        errorMessage = nil
        defer { isLoadingPatientSummary = false }

        do {
            presentedPatientSummary = try await patientReferenceService.fetchSummary(for: patient)
        } catch {
            errorMessage = "Could not load patient summary: \(error.localizedDescription)"
            matchState = .lookupError
        }
    }
}
#else
@Observable
@MainActor
final class PatientLookupViewModel {
    var searchQuery: String = ""
    var results: [Patient] = []
    var selectedPatient: Patient? = nil
    var selectedDraftForReview: SourceConsultation? = nil
    var isLoading = false
    var isLoadingPatientSummary = false
    var errorMessage: String? = nil
    var navigateToConsultation = false
    var presentedPatientSummary: PatientReferenceSummary? = nil

    enum MatchState: Hashable {
        case idle
        case exactMatch
        case multipleMatches
        case notFound
        case lookupError
    }

    var matchState: MatchState = .idle

    func search() async {
        results = []
        errorMessage = "Supabase SDK is not integrated. Patient search is unavailable."
    }

    func lookupByScannedValue(_ value: String) async {
        results = []
        errorMessage = "Supabase SDK is not integrated. Patient lookup is unavailable."
    }

    func selectPatient(_ patient: Patient) async {
        presentedPatientSummary = PatientReferenceSummary(
            patient: patient,
            latestEncounter: nil,
            latestConsultation: nil,
            pendingDraft: nil,
            lastUpdatedAt: Date()
        )
    }

    @discardableResult
    func startConsultationFromSummary() -> Patient? {
        guard let patient = presentedPatientSummary?.patient else { return nil }
        selectedPatient = patient
        presentedPatientSummary = nil
        navigateToConsultation = true
        return patient
    }

    @discardableResult
    func continuePendingDraft() -> SourceConsultation? { nil }

    func clearSelection() {
        selectedPatient = nil
        selectedDraftForReview = nil
        navigateToConsultation = false
    }
}
#endif
