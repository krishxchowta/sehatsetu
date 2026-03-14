import Foundation

// MARK: - Activity Event

/// Matches `activity_events` table from Phase 5.
struct ActivityEvent: Codable, Identifiable, Hashable {
    let id: UUID
    let type: String
    let title: String
    let description: String?
    let patientId: UUID?
    let entityId: UUID?
    let entityType: String?
    let isRead: Bool
    let actorId: UUID?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id, type, title, description
        case patientId = "patient_id"
        case entityId = "entity_id"
        case entityType = "entity_type"
        case isRead = "is_read"
        case actorId = "actor_id"
        case createdAt = "created_at"
    }

    var eventIcon: String {
        switch type {
        case "draft_ready": return "doc.text.fill"
        case "processing_failed": return "exclamationmark.triangle.fill"
        case "approval_requested": return "checkmark.circle.fill"
        case "consultation_approved": return "checkmark.seal.fill"
        case "consultation_rejected": return "xmark.circle.fill"
        default: return "bell.fill"
        }
    }

    var eventColor: String {
        switch type {
        case "draft_ready", "consultation_approved": return "green"
        case "processing_failed", "consultation_rejected": return "red"
        case "approval_requested": return "orange"
        default: return "blue"
        }
    }
}
