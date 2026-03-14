import Foundation

// MARK: - Encounter

struct Encounter: Codable, Identifiable, Hashable {
    let id: UUID
    let patientId: UUID
    let encounteredAt: String
    let chiefComplaint: String?
    let status: String
    let createdBy: UUID?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case patientId = "patient_id"
        case encounteredAt = "encountered_at"
        case chiefComplaint = "chief_complaint"
        case legacyChiefComplaint = "notes_summary"
        case status
        case createdBy = "created_by"
        case legacyCreatedBy = "provider_id"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        patientId = try container.decode(UUID.self, forKey: .patientId)
        let createdAtValue = try container.decode(String.self, forKey: .createdAt)
        createdAt = createdAtValue
        encounteredAt =
            try container.decodeIfPresent(String.self, forKey: .encounteredAt)
            ?? createdAtValue
        chiefComplaint =
            try container.decodeIfPresent(String.self, forKey: .chiefComplaint)
            ?? container.decodeIfPresent(String.self, forKey: .legacyChiefComplaint)
        status = try container.decode(String.self, forKey: .status)
        createdBy =
            try container.decodeIfPresent(UUID.self, forKey: .createdBy)
            ?? container.decodeIfPresent(UUID.self, forKey: .legacyCreatedBy)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(patientId, forKey: .patientId)
        try container.encode(encounteredAt, forKey: .encounteredAt)
        try container.encodeIfPresent(chiefComplaint, forKey: .chiefComplaint)
        try container.encode(status, forKey: .status)
        try container.encodeIfPresent(createdBy, forKey: .createdBy)
        try container.encode(createdAt, forKey: .createdAt)
    }
}

// MARK: - Encounter with Patient (joined query result)

struct EncounterWithPatient: Codable, Identifiable {
    let encounter: Encounter
    let patient: Patient

    var id: UUID { encounter.id }
}
