import Foundation

enum PatientRecordSection: String, CaseIterable, Identifiable {
    case overview
    case encounters
    case consultations
    case medications
    case history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .encounters: return "Encounters"
        case .consultations: return "Consultations"
        case .medications: return "Medications"
        case .history: return "History"
        }
    }
}

struct PrescriptionDraftItem: Identifiable, Hashable {
    let id = UUID()
    var medicationName: String = ""
    var dosage: String = ""
    var frequency: String = "1-0-1"
    var duration: String = "5 days"
    var instructions: String = ""
}

private enum JSONValue: Decodable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case array([JSONValue])
    case object([String: JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .null
        }
    }

    var stringValue: String {
        switch self {
        case .string(let value):
            return value
        case .number(let value):
            return String(value)
        case .bool(let value):
            return value ? "true" : "false"
        case .array(let values):
            return values.map(\.stringValue).joined(separator: ", ")
        case .object(let values):
            if let type = values["type"]?.stringValue, !type.isEmpty {
                return type
            }
            return values
                .sorted { $0.key < $1.key }
                .map { "\($0.key): \($0.value.stringValue)" }
                .joined(separator: ", ")
        case .null:
            return ""
        }
    }
}

struct PrescriptionItemRecord: Codable, Identifiable, Hashable {
    let id: UUID
    let medicationName: String
    let dosage: String?
    let frequency: String?
    let duration: String?
    let instructions: String?
    let status: String
    let dispensedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case medicationName = "medication_name"
        case dosage
        case frequency
        case duration
        case instructions
        case status
        case dispensedAt = "dispensed_at"
    }
}

struct PrescriptionRecord: Codable, Identifiable, Hashable {
    let id: UUID
    let patientId: UUID
    let encounterId: UUID
    let consultationId: UUID?
    let doctorId: UUID?
    let status: String
    let createdAt: String
    let updatedAt: String?
    let prescriptionItems: [PrescriptionItemRecord]

    enum CodingKeys: String, CodingKey {
        case id
        case patientId = "patient_id"
        case encounterId = "encounter_id"
        case consultationId = "consultation_id"
        case doctorId = "doctor_id"
        case status
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case prescriptionItems = "prescription_items"
    }
}

struct TimelineEvent: Decodable, Identifiable, Hashable {
    let id: UUID
    let patientId: UUID
    let eventType: String
    let createdBy: UUID?
    let occurredAt: String
    let metadataSummary: String

    enum CodingKeys: String, CodingKey {
        case id
        case patientId = "patient_id"
        case eventType = "event_type"
        case createdBy = "created_by"
        case occurredAt = "occurred_at"
        case eventMetadata = "event_metadata"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        patientId = try container.decode(UUID.self, forKey: .patientId)
        eventType = try container.decode(String.self, forKey: .eventType)
        createdBy = try container.decodeIfPresent(UUID.self, forKey: .createdBy)
        occurredAt = try container.decodeIfPresent(String.self, forKey: .occurredAt) ?? ""

        if let text = try? container.decode(String.self, forKey: .eventMetadata) {
            metadataSummary = text
        } else if let json = try? container.decode(JSONValue.self, forKey: .eventMetadata) {
            let summary = json.stringValue
            metadataSummary = summary.isEmpty ? eventType.replacingOccurrences(of: "_", with: " ") : summary
        } else {
            metadataSummary = eventType.replacingOccurrences(of: "_", with: " ")
        }
    }
}

struct PatientRecordHistory: Identifiable, Hashable {
    let patient: Patient
    let latestEncounter: Encounter?
    let latestConsultation: Consultation?
    let latestPrescription: PrescriptionRecord?
    let encounters: [Encounter]
    let consultations: [Consultation]
    let prescriptions: [PrescriptionRecord]
    let timelineEvents: [TimelineEvent]

    var id: UUID { patient.id }

    var latestMedicationCount: Int {
        latestPrescription?.prescriptionItems.count ?? latestConsultation?.displayPrescription.count ?? 0
    }

    var latestDiagnosticCount: Int {
        latestConsultation?.displayDiagnosticTests.count ?? 0
    }

    var workflowStatusText: String {
        if let latestConsultation {
            switch latestConsultation.status {
            case .approved:
                return "Doctor approved record is visible downstream."
            case .pendingApproval, .underReview, .draft:
                return "Draft remains clinician-controlled until approval."
            case .rejected:
                return "Latest consultation was rejected and needs attention."
            case .archived:
                return "Latest consultation is archived."
            }
        }
        return "No consultation has been recorded yet."
    }
}
