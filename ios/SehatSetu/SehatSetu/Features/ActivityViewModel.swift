import Foundation
import Observation

#if canImport(Supabase)
import Supabase
#endif

#if canImport(Supabase)
@Observable
@MainActor
final class ActivityViewModel {
    private let supabase = SupabaseManager.shared

    var events: [ActivityEvent] = []
    var isLoading = false
    var unreadCount: Int { events.filter { !$0.isRead }.count }

    func load(actorId: UUID) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let fetched: [ActivityEvent] = try await supabase.client
                .from("activity_events")
                .select()
                .order("created_at", ascending: false)
                .limit(50)
                .execute()
                .value
            events = fetched
        } catch {
            print("[ActivityVM] Load error: \(error)")
        }
    }

    func markAllRead(actorId: UUID) async {
        do {
            try await supabase.client
                .from("activity_events")
                .update(["is_read": true])
                .eq("actor_id", value: actorId.uuidString)
                .eq("is_read", value: false)
                .execute()
            
            // The DB update already set is_read = true; reload to get fresh state.
            await load(actorId: actorId)
        } catch {
            print("[ActivityVM] Mark read error: \(error)")
        }
    }
}
#else
@Observable
@MainActor
final class ActivityViewModel {
    var events: [ActivityEvent] = []
    var isLoading = false
    var unreadCount: Int { events.filter { !$0.isRead }.count }

    func load(actorId: UUID) async {
        events = []
    }

    func markAllRead(actorId: UUID) async {
        events = events.map { event in
            ActivityEvent(
                id: event.id,
                type: event.type,
                title: event.title,
                description: event.description,
                patientId: event.patientId,
                entityId: event.entityId,
                entityType: event.entityType,
                isRead: true,
                actorId: event.actorId,
                createdAt: event.createdAt
            )
        }
    }
}
#endif
