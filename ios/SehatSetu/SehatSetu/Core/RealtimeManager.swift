import Foundation
import Observation

#if canImport(Supabase)
import Supabase
#endif

/// Manages Supabase Realtime channel subscriptions.
/// Each screen that needs live updates subscribes here by channel name.
#if canImport(Supabase)
@Observable
@MainActor
final class RealtimeManager {
    static let shared = RealtimeManager()
    private let supabase = SupabaseManager.shared

    // Track active channels
    private var channels: [String: RealtimeChannelV2] = [:]

    // Latest realtime payloads published to subscribers
    var latestSourceConsultationChange: [String: AnyJSON]? = nil
    var latestConsultationChange: [String: AnyJSON]? = nil
    var latestActivityEvent: [String: AnyJSON]? = nil
    var latestQueueChange: [String: AnyJSON]? = nil

    private init() {}

    // MARK: - Subscribe to source_consultation changes for a specific id

    func subscribeToSourceConsultation(id: UUID) async {
        let channelName = "source_consultation:\(id.uuidString)"
        guard channels[channelName] == nil else { return }

        let channel = supabase.client.channel(channelName)
        let changes = channel.postgresChange(
            AnyAction.self,
            schema: "public",
            table: "source_consultations",
            filter: .eq("id", value: id.uuidString)
        )

        do {
            try await channel.subscribeWithError()
            channels[channelName] = channel
            print("[Realtime] Subscribed to \(channelName)")

            Task { @MainActor [weak self] in
                for await change in changes {
                    switch change {
                    case .insert(let action):
                        self?.latestSourceConsultationChange = action.record
                    case .update(let action):
                        self?.latestSourceConsultationChange = action.record
                    case .delete(let action):
                        self?.latestSourceConsultationChange = action.oldRecord
                    }
                }
            }
        } catch {
            print("[Realtime] Failed to subscribe to \(channelName): \(error)")
        }
    }

    // MARK: - Subscribe to activity_events for current doctor

    func subscribeToActivityEvents(actorId: UUID) async {
        let channelName = "activity_events:\(actorId.uuidString)"
        guard channels[channelName] == nil else { return }

        let channel = supabase.client.channel(channelName)
        let insertions = channel.postgresChange(
            InsertAction.self,
            schema: "public",
            table: "activity_events",
            filter: .eq("actor_id", value: actorId.uuidString)
        )

        do {
            try await channel.subscribeWithError()
            channels[channelName] = channel
            print("[Realtime] Subscribed to \(channelName)")

            Task { @MainActor [weak self] in
                for await change in insertions {
                    self?.latestActivityEvent = change.record
                }
            }
        } catch {
            print("[Realtime] Failed to subscribe to \(channelName): \(error)")
        }
    }

    // MARK: - Subscribe to consultation changes

    func subscribeToConsultation(id: UUID) async {
        let channelName = "consultation:\(id.uuidString)"
        guard channels[channelName] == nil else { return }

        let channel = supabase.client.channel(channelName)
        let changes = channel.postgresChange(
            AnyAction.self,
            schema: "public",
            table: "consultations",
            filter: .eq("id", value: id.uuidString)
        )

        do {
            try await channel.subscribeWithError()
            channels[channelName] = channel
            print("[Realtime] Subscribed to \(channelName)")

            Task { @MainActor [weak self] in
                for await change in changes {
                    switch change {
                    case .insert(let action):
                        self?.latestConsultationChange = action.record
                    case .update(let action):
                        self?.latestConsultationChange = action.record
                    case .delete(let action):
                        self?.latestConsultationChange = action.oldRecord
                    }
                }
            }
        } catch {
            print("[Realtime] Failed to subscribe to \(channelName): \(error)")
        }
    }

    // MARK: - Subscribe to queue changes after approval

    func subscribeToQueueUpdates(consultationId: UUID) async {
        await subscribeToQueueTable("pharmacy_queue", consultationId: consultationId)
        await subscribeToQueueTable("lab_queue", consultationId: consultationId)
    }

    private func subscribeToQueueTable(_ table: String, consultationId: UUID) async {
        let channelName = "\(table):\(consultationId.uuidString)"
        guard channels[channelName] == nil else { return }

        let channel = supabase.client.channel(channelName)
        let changes = channel.postgresChange(
            AnyAction.self,
            schema: "public",
            table: table,
            filter: .eq("consultation_id", value: consultationId.uuidString)
        )

        do {
            try await channel.subscribeWithError()
            channels[channelName] = channel
            print("[Realtime] Subscribed to \(channelName)")

            Task { @MainActor [weak self] in
                for await change in changes {
                    switch change {
                    case .insert(let action):
                        self?.latestQueueChange = action.record
                    case .update(let action):
                        self?.latestQueueChange = action.record
                    case .delete(let action):
                        self?.latestQueueChange = action.oldRecord
                    }
                }
            }
        } catch {
            print("[Realtime] Failed to subscribe to \(channelName): \(error)")
        }
    }

    // MARK: - Unsubscribe

    func unsubscribe(channelName: String) async {
        if let channel = channels[channelName] {
            await channel.unsubscribe()
            channels.removeValue(forKey: channelName)
            print("[Realtime] Unsubscribed from \(channelName)")
        }
    }

    func unsubscribeAll() async {
        for (name, channel) in channels {
            await channel.unsubscribe()
            print("[Realtime] Unsubscribed from \(name)")
        }
        channels.removeAll()
    }
}
#else
@Observable
@MainActor
final class RealtimeManager {
    static let shared = RealtimeManager()

    var latestSourceConsultationChange: [String: String]? = nil
    var latestConsultationChange: [String: String]? = nil
    var latestActivityEvent: [String: String]? = nil
    var latestQueueChange: [String: String]? = nil

    private init() {}

    func subscribeToSourceConsultation(id: UUID) async {}

    func subscribeToActivityEvents(actorId: UUID) async {}

    func subscribeToConsultation(id: UUID) async {}

    func subscribeToQueueUpdates(consultationId: UUID) async {}

    func unsubscribe(channelName: String) async {}

    func unsubscribeAll() async {}
}
#endif
