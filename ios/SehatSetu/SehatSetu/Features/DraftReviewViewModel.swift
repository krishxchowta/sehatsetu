import Foundation
import Observation

#if canImport(Supabase)
import Supabase
#endif

struct ConsultationEditorState: Equatable {
    var chiefComplaint: String = ""
    var diagnosis: String = ""
    var symptoms: String = ""
    var notes: String = ""
    var diagnosticTests: String = ""
    var followupInstructions: String = ""
    var prescription: String = ""
    var translatedPatientSpeech: String = ""
    var originalLanguage: String = ""

    init() {}

    init(consultation: Consultation) {
        chiefComplaint = consultation.displayChiefComplaint ?? ""
        diagnosis = consultation.displayDiagnosis ?? ""
        symptoms = consultation.displaySymptoms.joined(separator: ", ")
        notes = consultation.displayNotes ?? ""
        diagnosticTests = consultation.displayDiagnosticTests.joined(separator: "\n")
        followupInstructions = consultation.displayFollowUpInstructions ?? ""
        prescription = consultation.displayPrescription
            .map { item in
                [item.name ?? item.drugFallback, item.dosage ?? "", item.frequency ?? "", item.duration ?? ""]
                    .joined(separator: " | ")
            }
            .joined(separator: "\n")
        translatedPatientSpeech = consultation.displayTranslatedPatientSpeech ?? ""
        originalLanguage = consultation.displayOriginalLanguage ?? consultation.consultationLanguage
    }
}

#if canImport(Supabase)
@Observable
@MainActor
final class DraftReviewViewModel {
    private let repository = ConsultationRepository.shared
    private let realtimeListener = RealtimeQueueListener.shared
    private let apiClient = BackendAPIClient.shared

    private struct ConsultationUpdatePayload: Encodable {
        struct SummaryData: Encodable {
            let symptoms: [String]
            let clinicalNotes: String
            let provisionalImpression: String
            let recommendedTests: [String]
            let prescriptionSuggestions: [Consultation.PrescriptionSuggestion]
            let followUpSuggestion: String
            let translatedPatientSpeech: String
            let originalLanguage: String

            enum CodingKeys: String, CodingKey {
                case symptoms
                case clinicalNotes = "clinical_notes"
                case provisionalImpression = "provisional_impression"
                case recommendedTests = "recommended_tests"
                case prescriptionSuggestions = "prescription_suggestions"
                case followUpSuggestion = "follow_up_suggestion"
                case translatedPatientSpeech = "translated_patient_speech"
                case originalLanguage = "original_language"
            }
        }

        let summaryData: SummaryData
        let notes: String
        let diagnosis: String?
        let chiefComplaint: String?
        let symptoms: [String]
        let diagnosticTests: [String]
        let prescription: [Consultation.PrescriptionSuggestion]
        let followupInstructions: String?
        let translatedPatientSpeech: String?
        let originalLanguage: String?

        enum CodingKeys: String, CodingKey {
            case summaryData = "summary_data"
            case notes
            case diagnosis
            case chiefComplaint = "chief_complaint"
            case symptoms
            case diagnosticTests = "diagnostic_tests"
            case prescription
            case followupInstructions = "followup_instructions"
            case translatedPatientSpeech = "translated_patient_speech"
            case originalLanguage = "original_language"
        }
    }

    private struct ConsultationUpdateResponse: Decodable {
        let consultation: Consultation
    }

    let sourceConsultationId: UUID?
    let consultationId: UUID?
    var sourceConsultation: SourceConsultation? = nil
    var linkedConsultation: Consultation? = nil
    var editor = ConsultationEditorState()
    var isLoading = false
    var isSavingEdits = false
    var errorMessage: String? = nil
    var routedQueues: [String] = []
    var approvalMessage: String? = nil
    private var hydratedConsultationId: UUID? = nil

    init(sourceConsultationId: UUID?, consultationId: UUID? = nil) {
        self.sourceConsultationId = sourceConsultationId
        self.consultationId = consultationId
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        await refresh()
        await realtimeListener.startListening(
            sourceConsultationId: sourceConsultation?.id ?? sourceConsultationId,
            consultationId: linkedConsultation?.id ?? consultationId
        )
    }

    func refresh() async {
        await fetchSourceConsultation()
        await fetchLinkedConsultation()
    }

    private func fetchSourceConsultation() async {
        guard let sourceConsultationId else { return }
        do {
            sourceConsultation = try await repository.fetchSourceConsultation(id: sourceConsultationId)
        } catch {
            errorMessage = "Could not load draft: \(error.localizedDescription)"
        }
    }

    private func fetchLinkedConsultation() async {
        do {
            if let sourceConsultationId {
                linkedConsultation = try await repository.fetchLinkedConsultation(sourceConsultationId: sourceConsultationId)
            }

            if linkedConsultation == nil, let consultationId {
                linkedConsultation = try await repository.fetchConsultation(id: consultationId)
            }

            if sourceConsultation == nil, let linkedSourceId = linkedConsultation?.sourceConsultationId {
                sourceConsultation = try? await repository.fetchSourceConsultation(id: linkedSourceId)
            }

            if let consultation = linkedConsultation, hydratedConsultationId != consultation.id {
                editor = ConsultationEditorState(consultation: consultation)
                hydratedConsultationId = consultation.id
            }
        } catch {
            print("[DraftReviewVM] No linked consultation yet")
        }
    }

    // Called by RealtimeManager change notifications
    func handleRealtimeChange() async {
        await fetchSourceConsultation()
        await fetchLinkedConsultation()
    }

    @discardableResult
    func saveEdits() async -> Bool {
        guard let consultation = linkedConsultation else { return false }

        let symptoms = splitList(editor.symptoms)
        let tests = splitList(editor.diagnosticTests)
        let prescription = parsePrescription(editor.prescription)
        let trimmedDiagnosis = trimmed(editor.diagnosis)
        let trimmedChiefComplaint = trimmed(editor.chiefComplaint)
        let trimmedFollowUp = trimmed(editor.followupInstructions)
        let trimmedTranslatedSpeech = trimmed(editor.translatedPatientSpeech)
        let trimmedOriginalLanguage = trimmed(editor.originalLanguage)

        let payload = ConsultationUpdatePayload(
            summaryData: .init(
                symptoms: symptoms,
                clinicalNotes: editor.notes,
                provisionalImpression: trimmedDiagnosis ?? trimmedChiefComplaint ?? "Pending doctor validation",
                recommendedTests: tests,
                prescriptionSuggestions: prescription,
                followUpSuggestion: trimmedFollowUp ?? "",
                translatedPatientSpeech: trimmedTranslatedSpeech ?? "",
                originalLanguage: trimmedOriginalLanguage ?? consultation.consultationLanguage
            ),
            notes: editor.notes,
            diagnosis: trimmedDiagnosis,
            chiefComplaint: trimmedChiefComplaint,
            symptoms: symptoms,
            diagnosticTests: tests,
            prescription: prescription,
            followupInstructions: trimmedFollowUp,
            translatedPatientSpeech: trimmedTranslatedSpeech,
            originalLanguage: trimmedOriginalLanguage
        )

        isSavingEdits = true
        errorMessage = nil
        defer { isSavingEdits = false }

        do {
            let response: ConsultationUpdateResponse = try await apiClient.patchJSON(
                path: "/api/consultations/\(consultation.id.uuidString)",
                body: payload
            )
            linkedConsultation = response.consultation
            editor = ConsultationEditorState(consultation: response.consultation)
            hydratedConsultationId = response.consultation.id
            approvalMessage = "Draft updated. Review the changes and approve when ready."
            return true
        } catch {
            errorMessage = "Could not save doctor edits: \(error.localizedDescription)"
            return false
        }
    }

    private func trimmed(_ value: String) -> String? {
        let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? nil : result
    }

    private func splitList(_ value: String) -> [String] {
        value
            .components(separatedBy: CharacterSet(charactersIn: ",\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func parsePrescription(_ value: String) -> [Consultation.PrescriptionSuggestion] {
        value
            .split(separator: "\n")
            .map { line in
                line.split(separator: "|", omittingEmptySubsequences: false)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            }
            .filter { !$0.isEmpty && !$0[0].isEmpty }
            .map { parts in
                Consultation.PrescriptionSuggestion(
                    id: nil,
                    name: parts[safe: 0],
                    dosage: parts[safe: 1],
                    frequency: parts[safe: 2],
                    duration: parts[safe: 3]
                )
            }
    }
}
#else
@Observable
@MainActor
final class DraftReviewViewModel {
    let sourceConsultationId: UUID?
    let consultationId: UUID?
    var sourceConsultation: SourceConsultation? = nil
    var linkedConsultation: Consultation? = nil
    var editor = ConsultationEditorState()
    var isLoading = false
    var isSavingEdits = false
    var errorMessage: String? = nil
    var routedQueues: [String] = []
    var approvalMessage: String? = nil

    init(sourceConsultationId: UUID?, consultationId: UUID? = nil) {
        self.sourceConsultationId = sourceConsultationId
        self.consultationId = consultationId
    }

    func load() async {
        errorMessage = "Supabase SDK is not integrated. Draft review is unavailable."
    }

    func refresh() async {}

    func handleRealtimeChange() async {}

    @discardableResult
    func saveEdits() async -> Bool { false }
}
#endif

private extension Array where Element == String {
    subscript(safe index: Int) -> String? {
        guard indices.contains(index) else { return nil }
        let value = self[index].trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
