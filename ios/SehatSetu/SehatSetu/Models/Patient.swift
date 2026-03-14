import Foundation

// MARK: - Patient

struct Patient: Codable, Identifiable, Hashable {
    let id: UUID
    let internalPatientId: String
    let abhaId: String?
    let fullName: String
    let dateOfBirth: String?
    let gender: String?
    let phone: String?
    let preferredLanguage: String
    let caregiverName: String?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case internalPatientId = "internal_patient_id"
        case internalId = "internal_id"
        case abhaId = "abha_id"
        case abhaNumber = "abha_number"
        case fullName = "full_name"
        case firstName = "first_name"
        case lastName = "last_name"
        case dateOfBirth = "date_of_birth"
        case dob
        case gender
        case phone
        case preferredLanguage = "preferred_language"
        case caregiverName = "caregiver_name"
        case createdAt = "created_at"
    }

    init(
        id: UUID,
        internalPatientId: String,
        abhaId: String?,
        fullName: String,
        dateOfBirth: String?,
        gender: String?,
        phone: String?,
        preferredLanguage: String,
        caregiverName: String?,
        createdAt: String
    ) {
        self.id = id
        self.internalPatientId = internalPatientId
        self.abhaId = abhaId
        self.fullName = fullName
        self.dateOfBirth = dateOfBirth
        self.gender = gender
        self.phone = phone
        self.preferredLanguage = preferredLanguage
        self.caregiverName = caregiverName
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)

        // Prefer `internal_patient_id`, fall back to `internal_id` (DB column name),
        // then fall back gracefully to avoid a decode crash.
        internalPatientId =
            (try? container.decodeIfPresent(String.self, forKey: .internalPatientId))?
            .flatMap { $0.isEmpty ? nil : $0 }
            ?? (try? container.decodeIfPresent(String.self, forKey: .internalId))?
            .flatMap { $0.isEmpty ? nil : $0 }
            ?? "-"

        abhaId =
            try container.decodeIfPresent(String.self, forKey: .abhaId)
            ?? container.decodeIfPresent(String.self, forKey: .abhaNumber)

        if let fullName = try container.decodeIfPresent(String.self, forKey: .fullName),
           !fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.fullName = fullName
        } else {
            let firstName = try container.decodeIfPresent(String.self, forKey: .firstName) ?? ""
            let lastName = try container.decodeIfPresent(String.self, forKey: .lastName) ?? ""
            let combinedName = [firstName, lastName]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            self.fullName = combinedName.isEmpty ? internalPatientId : combinedName
        }

        dateOfBirth =
            try container.decodeIfPresent(String.self, forKey: .dateOfBirth)
            ?? container.decodeIfPresent(String.self, forKey: .dob)
        gender = try container.decodeIfPresent(String.self, forKey: .gender)
        phone = try container.decodeIfPresent(String.self, forKey: .phone)
        preferredLanguage = try container.decodeIfPresent(String.self, forKey: .preferredLanguage) ?? "English"
        caregiverName = try container.decodeIfPresent(String.self, forKey: .caregiverName)
        createdAt = (try? container.decodeIfPresent(String.self, forKey: .createdAt)) ?? ""
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(internalPatientId, forKey: .internalPatientId)
        try container.encodeIfPresent(abhaId, forKey: .abhaId)
        try container.encode(fullName, forKey: .fullName)
        try container.encodeIfPresent(dateOfBirth, forKey: .dateOfBirth)
        try container.encodeIfPresent(gender, forKey: .gender)
        try container.encodeIfPresent(phone, forKey: .phone)
        try container.encode(preferredLanguage, forKey: .preferredLanguage)
        try container.encodeIfPresent(caregiverName, forKey: .caregiverName)
        try container.encode(createdAt, forKey: .createdAt)
    }

    /// Display initials for avatar placeholder
    var initials: String {
        let parts = fullName.split(separator: " ").prefix(2)
        return parts.map { String($0.prefix(1)).uppercased() }.joined()
    }

    /// Short identifier shown in UI
    var displayId: String {
        internalPatientId.uppercased().hasPrefix("SS-") ? internalPatientId : "SS-\(internalPatientId)"
    }
}

// MARK: - Doctor Profile

struct DoctorProfile: Codable, Identifiable {
    let id: UUID
    let fullName: String
    let role: String
    let email: String?
    let department: String?

    enum CodingKeys: String, CodingKey {
        case id
        case fullName = "full_name"
        case role
        case email
        case department
    }
}
