import Foundation
import UIKit

/// Writes structured audit log entries for mobile-originated actions.
/// Every source consultation INSERT will carry actor, timestamp, device, and capture source.
/// This satisfies Phase 6 traceability requirements without a separate local audit table.
struct AuditLogger {
    static let clientSource = "ios_doctor_app_v1"

    /// Returns a consistent audit metadata dictionary to embed in Supabase records.
    @MainActor
    static func mobileAuditMetadata(actorId: String) -> [String: String] {
        return [
            "actor_id": actorId,
            "client_source": clientSource,
            "captured_at": ISO8601DateFormatter().string(from: Date()),
            "device_model": UIDevice.current.model,
            "os_version": UIDevice.current.systemVersion
        ]
    }

    /// Logs a local audit event to console (can be extended to remote Supabase table in Phase 7).
    static func log(
        action: String,
        actorId: String,
        entityId: String? = nil,
        entityType: String? = nil,
        details: String? = nil
    ) {
        let entry = AuditEntry(
            action: action,
            actorId: actorId,
            entityId: entityId,
            entityType: entityType,
            details: details,
            timestamp: Date(),
            clientSource: clientSource
        )
        print("[AUDIT] \(entry)")
    }
}

struct AuditEntry: CustomStringConvertible {
    let action: String
    let actorId: String
    let entityId: String?
    let entityType: String?
    let details: String?
    let timestamp: Date
    let clientSource: String

    var description: String {
        "[\(timestamp.ISO8601Format())] \(action) | actor:\(actorId) | entity:\(entityType ?? "-"):\(entityId ?? "-") | \(details ?? "") | src:\(clientSource)"
    }
}
