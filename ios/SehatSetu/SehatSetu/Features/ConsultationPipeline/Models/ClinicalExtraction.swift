import Foundation

struct ClinicalExtraction: Codable, Hashable {
    let chiefComplaint: String
    let symptoms: [String]
    let diagnosis: String?
    let prescription: [PrescriptionItem]
    let diagnosticTests: [String]
    let followupInstructions: String?
    let translatedPatientSpeech: String
    let originalLanguage: String

    enum CodingKeys: String, CodingKey {
        case chiefComplaint = "chief_complaint"
        case symptoms
        case diagnosis
        case prescription
        case diagnosticTests = "diagnostic_tests"
        case followupInstructions = "followup_instructions"
        case translatedPatientSpeech = "translated_patient_speech"
        case originalLanguage = "original_language"
    }

    struct PrescriptionItem: Codable, Hashable, Identifiable {
        let drug: String
        let dosage: String
        let frequency: String
        let duration: String

        var id: String {
            [drug, dosage, frequency, duration].joined(separator: "|")
        }
    }

    var hasOrders: Bool {
        !prescription.isEmpty || !diagnosticTests.isEmpty
    }
}
